require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require 'yaml'
require_relative 'fake_store'
require_relative '../attach_build'
require_relative '../create_version'
require_relative '../store_status'
require_relative '../submit_for_review'

# 反映を待つ処理を、本当に待たずに時間切れまで進める。
module FastClock
  def sleep(seconds)
    FastClock.skipped += seconds
  end

  class << self
    attr_accessor :skipped
  end
  self.skipped = 0
end
Time.singleton_class.prepend(Module.new { def now = super + FastClock.skipped })
Object.prepend(FastClock)

class StoreToolsTest < Minitest::Test
  SUBMIT_WRITES = ['post reviewSubmissions', 'post reviewSubmissionItems', 'patch reviewSubmissions/new'].freeze
  KEYS = {
    'APP_STORE_CONNECT_KEY_ID' => 'key', 'APP_STORE_CONNECT_ISSUER_ID' => 'issuer',
    'APP_STORE_CONNECT_API_KEY' => OpenSSL::PKey::EC.generate('prime256v1').to_pem
  }.freeze

  def setup
    @store = FakeStore.current = FakeStore.new
  end

  # 戻り値は [出力, 止まった理由]。最後まで進んだときの理由は nil。
  def run_tool(name, version: '2.4.0', build: '45')
    original = ENV.to_h
    ENV.update(KEYS.merge('STORE_VERSION' => version, 'STORE_BUILD' => build))
    stopped = false
    out, err = capture_io do
      send(name)
    rescue SystemExit => e
      stopped = !e.success?
    end
    [out, stopped ? err : nil]
  ensure
    ENV.replace(original)
  end

  def assert_stops(name, reason, writes: [], **numbers)
    _, error = run_tool(name, **numbers)
    refute_nil error, '止まるはずが、最後まで進みました'
    assert_match reason, error
    assert_equal writes, @store.writes
  end

  def assert_submits(writes)
    out, error = run_tool(:submit_for_review)
    assert_nil error
    assert_match(/審査に出しました: 2\.4\.0 \(WAITING_FOR_REVIEW\) ビルド 45/, out)
    assert_equal writes, @store.writes
  end

  # ビルドを付ける

  def test_attach_replaces_the_build
    @store.attached['2.4.0'] = '44'
    out, error = run_tool(:attach_build)
    assert_nil error
    assert_match(/いまのビルド: 44\n付けました: 2\.4\.0 にビルド 45/, out)
    assert_equal '45', @store.attached['2.4.0']
    assert_equal 'PREPARE_FOR_SUBMISSION', @store.versions['2.4.0']
  end

  def test_attach_works_without_a_current_build_and_on_rejected_versions
    %w[REJECTED METADATA_REJECTED DEVELOPER_REJECTED INVALID_BINARY].each do |state|
      setup
      @store.versions['2.4.0'] = state
      @store.attached.delete('2.4.0')
      assert_nil run_tool(:attach_build).last
      assert_equal '45', @store.attached['2.4.0']
    end
  end

  def test_attach_does_nothing_when_already_attached
    out, error = run_tool(:attach_build)
    assert_nil error
    assert_match(/もうビルド 45 が付いています/, out)
    assert_empty @store.writes
  end

  def test_attach_stops_on_unusable_builds
    @store.attached['2.4.0'] = '44'
    assert_stops :attach_build, /見つかりません/, build: '99'
    assert_stops :attach_build, /2\.3\.0 のもの/, build: '30'
    {
      { processingState: 'PROCESSING' } => /まだ Apple が処理/, { processingState: 'INVALID' } => /使えません（INVALID）/,
      { expired: true } => /期限切れ/, { expired: nil } => /期限を確かめられません/
    }.each do |attributes, reason|
      @store.builds['45'] = @store.build('2.4.0', **attributes)
      assert_stops :attach_build, reason
    end
  end

  def test_attach_reports_refusal_and_lost_connection
    @store.attached['2.4.0'] = '44'
    @store.failures['patch appStoreVersions/ver-2.4.0'] = [403, { errors: [{ title: 'Forbidden' }] }]
    assert_match(/途中で失敗しました: .*Forbidden/, run_tool(:attach_build).last)
    @store.failures['patch appStoreVersions/ver-2.4.0'] = Faraday::ConnectionFailed.new('切断')
    assert_match(/途中で失敗しました: 切断/, run_tool(:attach_build).last)
    assert_equal '44', @store.attached['2.4.0']
  end

  def test_attach_waits_until_the_change_appears
    @store.attached['2.4.0'] = '44'
    @store.stale_reads = 2
    assert_nil run_tool(:attach_build).last
    assert_equal ['patch appStoreVersions/ver-2.4.0'], @store.writes
  end

  def test_attach_reports_when_the_change_never_appears
    @store.attached['2.4.0'] = '44'
    @store.on_write = ->(_) { @store.attached['2.4.0'] = '44'; nil }
    assert_match(/付いたことを確かめられません/, run_tool(:attach_build).last)
  end

  # 番号と版の状態（ビルドを付ける・審査に提出で共通）

  def test_both_stop_on_bad_numbers
    %i[attach_build submit_for_review].each do |tool|
      assert_stops tool, /バージョン番号が空/, version: ' '
      assert_stops tool, /バージョン番号の形/, version: '2.4'
      assert_stops tool, /ビルド番号が空/, build: ''
      ['045', '4 5', '45; echo x', "45\n46", '４５'].each { |build| assert_stops tool, /ビルド番号の形/, build: build }
      assert_stops tool, /2\.4\.1 ではありません/, version: '2.4.1'
      assert_stops tool, /2\.3\.0 ではありません/, version: '2.3.0'
    end
  end

  def test_both_stop_while_the_version_cannot_be_changed
    %i[attach_build submit_for_review].each do |tool|
      %w[WAITING_FOR_REVIEW IN_REVIEW PENDING_DEVELOPER_RELEASE SOMETHING_NEW].each do |state|
        @store.versions['2.4.0'] = state
        assert_stops tool, /#{state}.*この操作ができない状態/
      end
      @store.versions.delete('2.4.0')
      assert_stops tool, /公開前のバージョンがありません/
      @store.versions['2.4.0'] = 'PREPARE_FOR_SUBMISSION'
    end
  end

  def test_both_stop_without_changes_when_reading_fails
    %i[attach_build submit_for_review].each do |tool|
      @store.failures['get apps/app/appStoreVersions'] = [403, { errors: [{ title: 'Forbidden' }] }]
      assert_stops tool, /読み取れなかったため、何も変えずに止めました/
      @store.failures['get apps/app/appStoreVersions'] = Faraday::ConnectionFailed.new('切断')
      assert_stops tool, /読み取れなかったため、何も変えずに止めました: 切断/
    end
  end

  # 審査に提出

  def test_submit_creates_a_submission_with_only_the_version
    assert_submits SUBMIT_WRITES
    assert_equal({ state: 'WAITING_FOR_REVIEW', items: ['2.4.0'] }, @store.submissions['new'])
  end

  def test_submit_waits_until_each_change_appears
    @store.stale_reads = 2
    assert_submits SUBMIT_WRITES
  end

  def test_submit_stops_on_an_invalid_binary
    @store.versions['2.4.0'] = 'INVALID_BINARY'
    assert_stops :submit_for_review, /この操作ができない状態/
  end

  def test_submit_stops_on_build_problems
    assert_stops :submit_for_review, /付いているビルドは 45 で、44 ではありません/, build: '44'
    @store.attached.delete('2.4.0')
    assert_stops :submit_for_review, /ビルドが付いていません/
    @store.attached['2.4.0'] = '45'
    { { processingState: 'PROCESSING' } => /まだ Apple が処理/, { expired: true } => /期限切れ/, { expired: nil } => /期限を確かめられません/,
      { usesNonExemptEncryption: nil } => /暗号化の申告/ }.each do |attributes, reason|
      @store.builds['45'] = @store.build('2.4.0', **attributes)
      assert_stops :submit_for_review, reason
    end
  end

  def test_submit_stops_on_listing_problems
    @store.texts['ja']['whatsNew'] = nil
    @store.texts['en-US']['description'] = 'old'
    @store.images['ja'].pop
    @store.images['en-US'].first[:assetDeliveryState] = { state: 'UPLOAD_COMPLETE' }
    _, error = run_tool(:submit_for_review)
    assert_match(/\[ja\] release_notes が空です/, error)
    assert_match(/\[en-US\] description が fastlane\/metadata\/ と違います/, error)
    assert_match(/画像が fastlane\/screenshots\/ と違います: \[ja\]/, error)
    assert_match(/\[en-US\] Apple の処理が済んでいない画像/, error)
    assert_empty @store.writes
  end

  def test_submit_compares_every_text_and_the_image_contents
    FakeStore::TEXT_FILES.each do |attribute, file|
      setup
      @store.texts['ja'][attribute] = 'old'
      assert_stops :submit_for_review, /\[ja\] #{file} が fastlane/
    end
    setup
    @store.images['en-US'].last[:sourceFileChecksum] = 'old'
    assert_stops :submit_for_review, /画像が .*違います: \[en-US\]/
  end

  def test_submit_stops_when_images_or_a_language_are_missing
    @store.images['ja'] = []
    assert_stops :submit_for_review, /画像が .*違います: \[ja\]/
    @store.texts.delete('en-US')
    assert_stops :submit_for_review, /\[en-US\] ASC に言語がありません/
  end

  def test_submit_ignores_line_ending_differences
    @store.texts['ja']['description'] = "#{@store.texts['ja']['description'].gsub("\n", "\r\n")}\n"
    assert_submits SUBMIT_WRITES
  end

  def test_submit_never_leaves_the_subscription_behind
    @store.subscriptions = {}
    assert_stops :submit_for_review, /承認済みではありません（未登録）/
    ['MISSING_METADATA', 'READY_TO_SUBMIT', 'WAITING_FOR_REVIEW', 'REJECTED', 'SOMETHING_NEW'].each do |state|
      @store.subscriptions = { 'basematch.other' => 'APPROVED', 'basematch.pro.monthly' => state }
      assert_stops :submit_for_review, /承認済みではありません（#{state}）/
    end
  end

  def test_submit_stops_when_another_submission_is_open
    %w[WAITING_FOR_REVIEW IN_REVIEW UNRESOLVED_ISSUES CANCELING SOMETHING_NEW].each do |state|
      @store.submissions['other'] = { state: state, items: [] }
      assert_stops :submit_for_review, /終わっていない提出があります（#{state}）/
    end
  end

  def test_submit_stops_when_the_draft_has_something_else
    [['event'], ['2.4.0', 'event']].each do |items|
      @store.submissions['draft'] = { state: 'READY_FOR_REVIEW', items: items }
      assert_stops :submit_for_review, /このバージョン以外のもの/
    end
    @store.submissions = %w[a b].to_h { |id| [id, { state: 'READY_FOR_REVIEW', items: [] }] }
    assert_stops :submit_for_review, /下書きが2つ以上/
  end

  # 途中で失敗したあとのやり直し

  def test_submit_resumes_after_the_version_was_refused
    @store.failures['post reviewSubmissionItems'] = [409, { errors: [{ title: '足りない項目' }] }]
    _, error = run_tool(:submit_for_review)
    assert_match(/提出の準備で失敗しました: 足りない項目\nまだ提出していません/, error)
    @store.failures.clear
    @store.writes.clear
    assert_submits SUBMIT_WRITES.drop(1)
  end

  def test_submit_resumes_after_the_submission_was_refused
    @store.failures['patch reviewSubmissions/new'] = [409, { errors: [{ title: '断られた' }] }]
    assert_match(/提出に失敗しました: 断られた/, run_tool(:submit_for_review).last)
    assert_equal 'READY_FOR_REVIEW', @store.versions['2.4.0']
    @store.failures.clear
    @store.writes.clear
    assert_submits SUBMIT_WRITES.last(1)
  end

  def test_submit_ignores_items_removed_from_the_draft
    @store.submissions['new'] = { state: 'READY_FOR_REVIEW', items: ['removed'] }
    assert_submits SUBMIT_WRITES.drop(1)
  end

  def test_submit_resumes_when_the_reply_to_the_preparation_was_lost
    SUBMIT_WRITES.first(2).each_with_index do |lost, index|
      # 接続が切れた場合と、反映されたのに 504 が返り、fastlane が送り直した場合。
      [->(_) { raise Faraday::ConnectionFailed, '切断' }, ->(_) { [504, {}] }].each do |reply|
        setup
        @store.on_write = ->(request) { reply.call(request) if request == lost }
        assert_match(/提出の準備で失敗しました/, run_tool(:submit_for_review).last)
        @store.on_write = nil
        @store.writes.clear
        assert_submits SUBMIT_WRITES.drop(index + 1)
      end
    end
  end

  def test_submit_resumes_when_checking_the_draft_failed
    @store.failures['get appStoreVersions/ver-2.4.0'] = Faraday::ConnectionFailed.new('切断')
    assert_match(/まだ提出していません/, run_tool(:submit_for_review).last)
    @store.failures.clear
    @store.writes.clear
    assert_submits SUBMIT_WRITES.last(1)
  end

  def test_submit_is_not_repeated_when_only_the_reply_was_lost
    @store.on_write = ->(request) { raise Faraday::ConnectionFailed, '切断' if request.start_with?('patch') }
    assert_match(/提出に失敗しました: 切断\n提出できている場合もある/, run_tool(:submit_for_review).last)
    @store.on_write = nil
    @store.writes.clear
    assert_stops :submit_for_review, /WAITING_FOR_REVIEW/
  end

  def test_submit_stops_without_permission
    @store.failures['post reviewSubmissions'] = [403, { errors: [{ title: 'Forbidden' }] }]
    _, error = run_tool(:submit_for_review)
    assert_match(/提出の準備で失敗しました: .*Forbidden/, error)
    assert_equal ['post reviewSubmissions'], @store.writes.uniq
  end

  def test_submit_stops_when_the_version_never_becomes_ready
    @store.on_write = ->(_) { @store.versions['2.4.0'] = 'PREPARE_FOR_SUBMISSION'; nil }
    assert_stops :submit_for_review, /提出できる状態になりません/, writes: SUBMIT_WRITES.first(2)
  end

  def test_submit_stops_when_the_build_changes_midway
    @store.on_write = ->(_) { @store.attached['2.4.0'] = '44'; nil }
    assert_stops :submit_for_review, /ビルドが 44 に変わりました/, writes: SUBMIT_WRITES.first(2)
  end

  def test_submit_reports_when_the_result_never_appears
    @store.on_write = ->(request) { @store.versions['2.4.0'] = 'READY_FOR_REVIEW' if request.start_with?('patch'); nil }
    assert_match(/審査待ちになったことを確かめられません/, run_tool(:submit_for_review).last)
  end

  # 調べるだけ

  def test_status_shows_everything_without_changes
    @store.versions = { '2.9.0' => 'READY_FOR_DISTRIBUTION', '2.10.0' => 'READY_FOR_DISTRIBUTION', **@store.versions }
    @store.attached['2.10.0'] = '30'
    @store.subscriptions = {}
    out, error = run_tool(:show_status)
    assert_nil error
    assert_equal <<~TEXT, out
      公開中: 2.10.0 (READY_FOR_DISTRIBUTION) ビルド 30
      公開前: 2.4.0 (PREPARE_FOR_SUBMISSION) ビルド 45
      終わっていない提出: なし
      サブスク basematch.pro.monthly: 未登録
    TEXT
    assert_empty @store.writes
  end

  def test_status_shows_a_leftover_draft_and_no_build
    @store.attached.delete('2.4.0')
    @store.submissions['draft'] = { state: 'READY_FOR_REVIEW', items: [] }
    out, = run_tool(:show_status)
    assert_match(/公開前: .* ビルド なし\n終わっていない提出: READY_FOR_REVIEW/, out)
  end

  def test_status_continues_when_the_subscription_cannot_be_read
    @store.failures['get apps/app/subscriptionGroups'] = [403, { errors: [{ title: 'Forbidden' }] }]
    out, error = run_tool(:show_status)
    assert_nil error
    assert_match(/サブスク .*: 確かめられません（.*Forbidden.*）/, out)
    assert_stops :submit_for_review, /読み取れなかったため、何も変えずに止めました/
  end

  # 前からある操作

  def test_create_makes_a_version_only_when_nothing_is_unreleased
    assert_stops :create_version, /公開前のバージョンがすでにあります: 2\.4\.0/, version: '2.5.0'
    @store.versions.delete('2.4.0')
    assert_stops :create_version, /公開済みの 2\.3\.0 より大きくありません/, version: '2.3.0'
    out, error = run_tool(:create_version)
    assert_nil error
    assert_match(/できました: 2\.4\.0 \(PREPARE_FOR_SUBMISSION\)/, out)
    assert_equal ['post appStoreVersions'], @store.writes
  end

  def test_create_reports_a_refusal
    @store.versions.delete('2.4.0')
    @store.failures['post appStoreVersions'] = [403, { errors: [{ title: 'Forbidden' }] }]
    assert_match(/作成に失敗しました: .*Forbidden/, run_tool(:create_version).last)
  end

  def test_screenshot_check_changes_nothing
    ARGV.replace(['--check'])
    out, error = run_tool(:sync_screenshots)
    assert_nil error
    assert_match(/送れる状態です。何も変えていません/, out)
    @store.versions['2.4.0'] = 'WAITING_FOR_REVIEW'
    assert_stops :sync_screenshots, /審査待ちのため変えられません/
  ensure
    ARGV.clear
  end

  # まとめて読み込むと、require の書き忘れに気づけない。鍵も番号も渡さず、1 つずつ起動する。
  def test_each_script_starts_on_its_own
    {
      'attach_build.rb' => /バージョン番号が空/, 'create_version.rb' => /バージョン番号が空/,
      'submit_for_review.rb' => /バージョン番号が空/, 'store_status.rb' => /key not found: "APP_STORE_CONNECT_KEY_ID"/,
      'sync_screenshots.rb --check-local' => /\[ja\] \d+枚/
    }.each do |command, expected|
      env = [*KEYS.keys, 'STORE_VERSION', 'STORE_BUILD'].to_h { |name| [name, nil] }
      output, = Open3.capture2e(env, "ruby -Ku tools/appstore/#{command}", chdir: FakeStore::ROOT)
      assert_match expected, output.force_encoding('UTF-8')
    end
  end

  # 別々に書いてある設定のずれ

  def test_subscription_id_matches_the_app
    source = File.read("#{FakeStore::ROOT}/BaseMatch/Core/Purchases/AdFreeSubscription.swift", encoding: 'UTF-8')
    assert_includes source, "productID = \"#{SUBSCRIPTION_ID}\""
  end

  def workflow
    @workflow ||= YAML.safe_load(File.read("#{FakeStore::ROOT}/.github/workflows/store-upload.yml", encoding: 'UTF-8'))
  end

  # fastlane の代わりに、渡された lane と番号を表示する。
  def run_workflow(target, attempt: 1)
    step = workflow.dig('jobs', 'upload', 'steps').last
    Dir.mktmpdir do |dir|
      File.write("#{dir}/bundle", "#!/bin/sh\necho \"$* [$STORE_VERSION] [$STORE_BUILD]\"\n")
      File.chmod(0o755, "#{dir}/bundle")
      env = { 'PATH' => "#{dir}:#{ENV.fetch('PATH')}", 'TARGET' => target, 'STORE_VERSION' => '2.4.0', 'STORE_BUILD' => '45; x',
              'GITHUB_RUN_ATTEMPT' => attempt.to_s }
      output, status = Open3.capture2e(env, 'bash', '-e', '-c', step.fetch('run'))
      [output.force_encoding('UTF-8'), status]
    end
  end

  def test_workflow_runs_the_lane_for_each_choice
    # YAML 1.1 では on が true と読まれる。
    options = workflow.fetch(true).dig('workflow_dispatch', 'inputs', 'target', 'options')
    lanes = {
      '調べるだけ' => 'check_store_listing', 'バージョンを作る' => 'create_store_version', '画像だけ' => 'upload_screenshots_only',
      '文章だけ' => 'upload_text_only', '両方' => 'upload_metadata', 'ビルドを付ける' => 'attach_store_build', '審査に提出' => 'submit_store_version'
    }
    assert_equal lanes.keys, options
    lanes.each { |target, lane| assert_equal "exec fastlane #{lane} [2.4.0] [45; x]\n", run_workflow(target).first }
    refute run_workflow('知らないもの').last.success?
  end

  def test_workflow_refuses_to_submit_again_from_an_old_run
    output, status = run_workflow('審査に提出', attempt: 2)
    refute status.success?
    assert_match(/Run workflow/, output)
    refute_match(/fastlane/, output)
    assert run_workflow('調べるだけ', attempt: 2).last.success?
  end

  def test_workflow_passes_the_numbers_and_runs_only_on_main
    job = workflow.dig('jobs', 'upload')
    assert_equal "github.ref == 'refs/heads/main'", job['if']
    expected = { 'TARGET' => 'target', 'STORE_VERSION' => 'version', 'STORE_BUILD' => 'build' }
    assert_equal(expected.transform_values { |name| "${{ inputs.#{name} }}" }, job['steps'].last['env'].slice(*expected.keys))
  end

  def test_each_lane_runs_its_own_script
    fastfile = File.read("#{FakeStore::ROOT}/fastlane/Fastfile", encoding: 'UTF-8')
    {
      'check_store_listing' => ['sh("ruby", "../tools/appstore/store_status.rb")', 'sync_screenshots("--check")'],
      'create_store_version' => ['sh("ruby", "../tools/appstore/create_version.rb")'],
      'attach_store_build' => ['sh("ruby", "../tools/appstore/attach_build.rb")'],
      'submit_store_version' => ['sh("ruby", "../tools/appstore/submit_for_review.rb")']
    }.each { |lane, commands| assert_equal commands, fastfile[/lane :#{lane} do\n(.*?)^  end/m, 1].lines.map(&:strip) }
  end

  def test_only_the_submit_lane_submits
    fastfile = File.read("#{FakeStore::ROOT}/fastlane/Fastfile", encoding: 'UTF-8')
    assert_equal 1, fastfile.scan('submit_for_review').size
    assert_match(/^submit_for_review\(false\)$/, File.read("#{FakeStore::ROOT}/fastlane/Deliverfile", encoding: 'UTF-8'))
  end
end
