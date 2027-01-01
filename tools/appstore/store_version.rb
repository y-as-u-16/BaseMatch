# App Store Connect のバージョンとビルドを調べる共通部分。ここでは何も変えない。
require_relative 'store_connection'

PLATFORM = 'IOS'.freeze
# アプリ側の MARKETING_VERSION と同じ形にそろえる。
VERSION_FORMAT = /\A(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}\z/
BUILD_FORMAT = /\A[1-9][0-9]*\z/

VERSION_STATE = Spaceship::ConnectAPI::AppStoreVersion::AppVersionState
RELEASED_STATES = [VERSION_STATE::READY_FOR_DISTRIBUTION, VERSION_STATE::REPLACED_WITH_NEW_VERSION].freeze
# READY_FOR_REVIEW は、提出の下書きに入っただけで、まだ審査に出ていない状態。
SUBMITTABLE_STATES = [
  VERSION_STATE::PREPARE_FOR_SUBMISSION,
  VERSION_STATE::READY_FOR_REVIEW,
  VERSION_STATE::DEVELOPER_REJECTED,
  VERSION_STATE::REJECTED,
  VERSION_STATE::METADATA_REJECTED
].freeze
BUILD_CHANGEABLE_STATES = [*SUBMITTABLE_STATES, VERSION_STATE::INVALID_BINARY].freeze
BUILD_STATE = Spaceship::ConnectAPI::Build::ProcessingState

def requested_version
  version = ENV['STORE_VERSION'].to_s.strip
  abort('バージョン番号が空です。2.4.0 のように入れてください。') if version.empty?
  abort("バージョン番号の形が正しくありません: #{version.inspect}。2.4.0 のように、数字3つを点でつなげてください。") unless version.match?(VERSION_FORMAT)

  version
end

def requested_build
  build = ENV['STORE_BUILD'].to_s.strip
  abort('ビルド番号が空です。45 のように入れてください。') if build.empty?
  abort("ビルド番号の形が正しくありません: #{build.inspect}。45 のように、数字だけを入れてください。") unless build.match?(BUILD_FORMAT)

  build
end

def store_versions(app)
  app.get_app_store_versions(filter: { platform: PLATFORM })
end

# 公開済みと分かっている状態だけを除く。知らない状態が増えても、公開前として扱う。
def unreleased_versions(versions)
  versions.reject { |v| RELEASED_STATES.include?(v.app_version_state) }
end

def describe_versions(versions)
  versions.map { |v| "#{v.version_string} (#{v.app_version_state})" }.join(', ')
end

def build_number(version)
  version.build&.version
end

def version_line(version)
  "#{describe_versions([version])} ビルド #{build_number(version) || 'なし'}"
end

# 書き換える前の読み取りに使う。
def without_changes
  yield
rescue StandardError => e
  abort("App Store Connect から読み取れなかったため、何も変えずに止めました: #{e.message}")
end

def find_unreleased!(app, number, allowed_states)
  unreleased = unreleased_versions(store_versions(app))
  abort('公開前のバージョンがありません。「バージョンを作る」で作ってください。') if unreleased.empty?

  version = unreleased.find { |v| v.version_string == number }
  abort("公開前のバージョンは #{describe_versions(unreleased)} で、#{number} ではありません。何も変えていません。") if version.nil?
  return version if allowed_states.include?(version.app_version_state)

  abort("#{describe_versions([version])} は、この操作ができない状態です（審査に出ている、処理中など）。何も変えていません。")
end

def usable_problem(build)
  state = build.processing_state
  return "ビルド #{build.version} は、まだ Apple が処理しています。終わるのを待ってください。" if state == BUILD_STATE::PROCESSING
  return "ビルド #{build.version} は使えません（#{state}）。" unless state == BUILD_STATE::VALID

  "ビルド #{build.version} は期限切れか、期限を確かめられません。新しいビルドを上げてください。" unless build.expired == false
end

def reload(version)
  Spaceship::ConnectAPI::AppStoreVersion.get(
    app_store_version_id: version.id,
    includes: Spaceship::ConnectAPI::AppStoreVersion::ESSENTIAL_INCLUDES
  )
end

# 書き換えた直後は、古い内容が返ることがある。
def wait_for_version(version, timeout: 120)
  deadline = Time.now + timeout
  loop do
    current = reload(version)
    return current if yield(current)
    return nil if Time.now > deadline

    sleep 5
  end
end
