# App Store Connect の版・ビルド・提出・サブスクの状態を表示する。読み取るだけで、何も変えない。
#
#   bundle exec ruby tools/appstore/store_status.rb
require_relative 'review_state'

def show_status
  without_changes do
    connect!
    app = find_app
    versions = store_versions(app)
    unreleased = unreleased_versions(versions)
    # ASC は、置き換わった過去の版にも READY_FOR_DISTRIBUTION を返す。
    live = (versions - unreleased).max_by { |v| Gem::Version.new(v.version_string) }

    puts "公開中: #{live ? version_line(live) : 'なし'}"
    puts "公開前: #{unreleased.empty? ? 'なし' : unreleased.map { |v| version_line(v) }.join(', ')}"
    submissions = open_submissions(app).map(&:state)
    puts "終わっていない提出: #{submissions.empty? ? 'なし' : submissions.join(', ')}"
    puts "サブスク #{SUBSCRIPTION_ID}: #{subscription_state(app) || '未登録'}"
  end
end

if $PROGRAM_NAME == __FILE__
  $stdout.sync = true
  show_status
end
