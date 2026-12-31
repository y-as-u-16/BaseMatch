# App Store Connect に、編集できる新しいバージョンを作る。
#
# spaceship の ensure_version! は使わない。編集できるバージョンがあると、その番号を書き換えてしまうため。
#
#   STORE_VERSION=2.4.0 bundle exec ruby tools/appstore/create_version.rb
require_relative 'store_connection'

PLATFORM = 'IOS'.freeze
# アプリ側の MARKETING_VERSION と同じ形にそろえる。
VERSION_FORMAT = /\A(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}\z/

VERSION_STATE = Spaceship::ConnectAPI::AppStoreVersion::AppVersionState
RELEASED_STATES = [VERSION_STATE::READY_FOR_DISTRIBUTION, VERSION_STATE::REPLACED_WITH_NEW_VERSION].freeze
# fastlane/Deliverfile の automatic_release(true) と同じ「審査に通ったら自動で公開」。
RELEASE_TYPE = Spaceship::ConnectAPI::AppStoreVersion::ReleaseType::AFTER_APPROVAL

def requested_version
  version = ENV['STORE_VERSION'].to_s.strip
  abort('バージョン番号が空です。2.4.0 のように入れてください。') if version.empty?
  abort("バージョン番号の形が正しくありません: #{version.inspect}。2.4.0 のように、数字3つを点でつなげてください。") unless version.match?(VERSION_FORMAT)

  version
end

def store_versions(app)
  app.get_app_store_versions(filter: { platform: PLATFORM })
end

# 公開済みと分かっている状態だけを通す。知らない状態が増えても、作らない側に倒れる。
def check_no_unreleased!(versions)
  unreleased = versions.reject { |v| RELEASED_STATES.include?(v.app_version_state) }
  return if unreleased.empty?

  list = unreleased.map { |v| "#{v.version_string} (#{v.app_version_state})" }.join(', ')
  abort("公開前のバージョンがすでにあります: #{list}。新しく作らず、番号も変えていません。")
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

# GitHub Actions のログで、進み具合とエラーの順番が入れ替わらないようにする。
$stdout.sync = true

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
