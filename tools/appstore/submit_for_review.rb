# App Store Connect の公開前のバージョンを審査に出す。
#
# deliver の submit_for_review は使わない。ビルドを選び直すことがあり、前回の下書きが残っているとやり直せないため。
#
#   STORE_VERSION=2.4.0 STORE_BUILD=45 bundle exec ruby tools/appstore/submit_for_review.rb
require_relative 'review_state'
require_relative 'sync_screenshots'

METADATA_DIR = File.expand_path('../../fastlane/metadata', __dir__)
# fastlane/metadata/ のファイル名と、ASC の項目の対応。
TEXTS = {
  'description' => :description,
  'keywords' => :keywords,
  'release_notes' => :whats_new,
  'support_url' => :support_url,
  'marketing_url' => :marketing_url
}.freeze

SUBMITTED_STATES = [VERSION_STATE::WAITING_FOR_REVIEW, VERSION_STATE::IN_REVIEW].freeze

def build_problems(version, number)
  build = version.build
  return ['ビルドが付いていません。「ビルドを付ける」で付けてください。'] if build.nil?
  return ["付いているビルドは #{build.version} で、#{number} ではありません。"] unless build.version == number

  [
    ("ビルド #{number} は使えません（#{build.processing_state}）。" unless build.processing_state == 'VALID'),
    ("ビルド #{number} は期限切れか、期限を確かめられません。" unless build.expired == false),
    ("ビルド #{number} は、暗号化の申告が済んでいません。" if build.uses_non_exempt_encryption.nil?)
  ].compact
end

def normalize_text(text)
  text.to_s.gsub("\r\n", "\n").strip
end

def text_problems(localizations)
  localizations.flat_map do |loc|
    TEXTS.filter_map do |name, attribute|
      actual = normalize_text(loc.public_send(attribute))
      next "[#{loc.locale}] #{name} が空です。" if actual.empty?

      expected = normalize_text(File.read(File.join(METADATA_DIR, loc.locale, "#{name}.txt"), encoding: 'UTF-8'))
      "[#{loc.locale}] #{name} が fastlane/metadata/ と違います。" unless actual == expected
    end
  end
end

def listing_problems(version)
  localizations = version.get_app_store_version_localizations.select { |loc| LOCALE_DIRS.key?(loc.locale) }
  missing = LOCALE_DIRS.keys - localizations.map(&:locale)
  missing.map { |locale| "[#{locale}] ASC に言語がありません。" } +
    text_problems(localizations) +
    image_mismatches(version).map { |line| "画像が fastlane/screenshots/ と違います: #{line.strip}" } +
    unprocessed_images(version)
end

def unprocessed_images(version)
  problems = []
  each_set(version) do |loc, set|
    images = (set.nil? ? [] : set.app_screenshots).reject(&:complete?)
    problems << "[#{loc.locale}] Apple の処理が済んでいない画像があります: #{images.map(&:file_name).join(', ')}" if images.any?
  end
  problems
end

# 初めてのサブスクは、ASC の画面からアプリと一緒に出す決まり。API だけで出すと、サブスクが置き去りになる。
# https://developer.apple.com/documentation/appstoreconnectapi/submitting-subscriptions-and-subscription-groups-for-app-review
def subscription_problems(app)
  state = subscription_state(app)
  return [] if state == SUBSCRIPTION_APPROVED

  ["サブスク #{SUBSCRIPTION_ID} が承認済みではありません（#{state || '未登録'}）。" \
   '初めてのサブスクは、ASC の画面でアプリと一緒に提出してください（docs/SCREENSHOTS.md）。']
end

def submission_problems(submissions, version)
  drafts, in_progress = submissions.partition { |s| s.state == SUBMISSION_STATE::READY_FOR_REVIEW }
  problems = in_progress.map { |s| "終わっていない提出があります（#{s.state}）。ASC の画面で確かめてください。" }
  problems << '提出の下書きが2つ以上あります。ASC の画面で確かめてください。' if drafts.size > 1
  problems << '提出の下書きに、このバージョン以外のものが入っています。ASC の画面で外してください。' if drafts.any? { |d| !only_version?(d, version) }
  problems
end

def draft_items(draft)
  Spaceship::ConnectAPI::ReviewSubmissionItem.all(review_submission_id: draft.id, includes: 'appStoreVersion')
end

def only_version?(draft, version)
  draft_items(draft).all? { |item| item.app_store_version&.id == version.id }
end

def check_ready!(app, version, number, submissions)
  problems = build_problems(version, number) + listing_problems(version) +
             subscription_problems(app) + submission_problems(submissions, version)
  return if problems.empty?

  abort("提出できる状態ではないため、何も変えずに止めました。\n#{problems.map { |p| "  - #{p}" }.join("\n")}")
end

# 前回の途中で止まった下書きがあれば、作り直さずに続きから使う。
def prepare_draft!(app, version, draft)
  draft ||= app.create_review_submission(platform: PLATFORM)
  draft.add_app_store_version_to_review_items(app_store_version_id: version.id) if draft_items(draft).empty?
  draft
end

def wait_until_ready!(version, number)
  ready = wait_for_version(version) { |v| v.app_version_state == VERSION_STATE::READY_FOR_REVIEW }
  abort('下書きには入れましたが、提出できる状態になりません。まだ提出していません。同じ番号でもう一度実行すると、続きから始めます。') if ready.nil?
  return if build_number(ready) == number

  abort("確認のあいだに、付いているビルドが #{build_number(ready) || 'なし'} に変わりました。まだ提出していません。")
end

def submit!(draft, version)
  draft.submit_for_review
  submitted = wait_for_version(version) { |v| SUBMITTED_STATES.include?(v.app_version_state) }
  return submitted if submitted

  abort('提出は受け付けられましたが、審査待ちになったことを確かめられません。やり直す前に「調べるだけ」で確かめてください。')
rescue StandardError => e
  abort("提出に失敗しました: #{e.message}\n提出できている場合もあるため、やり直す前に「調べるだけ」で確かめてください。")
end

def submit_for_review
  version_number = requested_version
  number = requested_build
  check_local_files!

  app, version, draft = without_changes do
    connect!
    app = find_app
    version = find_unreleased!(app, version_number, SUBMITTABLE_STATES)
    submissions = open_submissions(app)
    check_ready!(app, version, number, submissions)
    [app, version, submissions.first]
  end

  puts "#{version_number}（ビルド #{number}、公開方法 #{version.release_type}）を審査に出します"
  begin
    draft = prepare_draft!(app, version, draft)
    wait_until_ready!(version, number)
  rescue StandardError => e
    abort("提出の準備で失敗しました: #{e.message}\nまだ提出していません。下書きが残っていても、直してから同じ番号でもう一度実行すれば、続きから始めます。")
  end
  submitted = submit!(draft, version)
  puts "審査に出しました: #{version_line(submitted)}"
end

if $PROGRAM_NAME == __FILE__
  $stdout.sync = true
  submit_for_review
end
