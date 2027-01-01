# App Store Connect に、編集できる新しいバージョンを作る。
#
# spaceship の ensure_version! は使わない。編集できるバージョンがあると、その番号を書き換えてしまうため。
#
#   STORE_VERSION=2.4.0 bundle exec ruby tools/appstore/create_version.rb
require_relative 'store_version'

# fastlane/Deliverfile の automatic_release(true) と同じ「審査に通ったら自動で公開」。
RELEASE_TYPE = Spaceship::ConnectAPI::AppStoreVersion::ReleaseType::AFTER_APPROVAL

def check_no_unreleased!(versions)
  unreleased = unreleased_versions(versions)
  return if unreleased.empty?

  abort("公開前のバージョンがすでにあります: #{describe_versions(unreleased)}。新しく作らず、番号も変えていません。")
end

def check_newer!(version, versions)
  latest = versions.map(&:version_string).max_by { |v| Gem::Version.new(v) }
  return if latest.nil? || Gem::Version.new(version) > Gem::Version.new(latest)

  abort("#{version} は、公開済みの #{latest} より大きくありません。作らずに止めました。")
end

def create!(app, version)
  Spaceship::ConnectAPI.post_app_store_version(
    app_id: app.id,
    attributes: { versionString: version, platform: PLATFORM, releaseType: RELEASE_TYPE }
  )
rescue StandardError => e
  # 応答が届かなかっただけで、ASC 側では作れていることがある。
  abort("作成に失敗しました: #{e.message}\n作れている場合もあるため、やり直す前に「調べるだけ」で確かめてください。")
end

# 作った直後は一覧に出ないことがあるため、出るまで待つ。
def verify_created!(app, version, timeout: 60)
  deadline = Time.now + timeout
  loop do
    created = store_versions(app).find { |v| v.version_string == version }
    if created
      return created if created.release_type == RELEASE_TYPE

      abort("#{version} はできましたが、公開方法が #{created.release_type} です。ASC で「自動でリリース」に直してください。")
    end
    abort("#{version} を作りましたが、一覧に出てきません。「調べるだけ」で確かめてください。") if Time.now > deadline

    sleep 5
  end
end

def create_version
  version = requested_version
  connect!
  app = find_app
  versions = store_versions(app)
  check_no_unreleased!(versions)
  check_newer!(version, versions)

  puts "#{version} を作ります"
  create!(app, version)
  puts '作成は受け付けられました。一覧に出るかを確かめます'
  created = verify_created!(app, version)
  puts "できました: #{created.version_string} (#{created.app_version_state})、審査に通ったら自動で公開"
end

if $PROGRAM_NAME == __FILE__
  # GitHub Actions のログで、進み具合とエラーの順番が入れ替わらないようにする。
  $stdout.sync = true
  create_version
end
