# App Store Connect の公開前のバージョンに、TestFlight へ上げたビルドを付ける。審査には出さない。
#
#   STORE_VERSION=2.4.0 STORE_BUILD=45 bundle exec ruby tools/appstore/attach_build.rb
require_relative 'store_version'

BUILD_STATE = Spaceship::ConnectAPI::Build::ProcessingState

def find_build!(app, version_number, number)
  builds = Spaceship::ConnectAPI::Build.all(app_id: app.id, build_number: number, platform: PLATFORM)
  abort("ビルド #{number} が見つかりません。TestFlight に上がっているかを確かめてください。何も変えていません。") if builds.empty?

  build = builds.find { |b| b.app_version == version_number }
  return build if build

  abort("ビルド #{number} は #{builds.map(&:app_version).join(', ')} のもので、#{version_number} には付けられません。何も変えていません。")
end

def check_usable!(build)
  abort("ビルド #{build.version} は、まだ Apple が処理しています。終わるのを待ってください。何も変えていません。") if build.processing_state == BUILD_STATE::PROCESSING
  abort("ビルド #{build.version} は使えません（#{build.processing_state}）。何も変えていません。") unless build.processing_state == BUILD_STATE::VALID
  abort("ビルド #{build.version} は期限切れか、期限を確かめられません。新しいビルドを上げてください。何も変えていません。") unless build.expired == false
end

def attach!(version, build)
  version.select_build(build_id: build.id)
  return if wait_for_version(version) { |v| v.build&.id == build.id }

  abort('受け付けられましたが、付いたことを確かめられません。「調べるだけ」で確かめてください。')
rescue StandardError => e
  abort("ビルドを付ける途中で失敗しました: #{e.message}\n付いている場合もあるため、やり直す前に「調べるだけ」で確かめてください。")
end

def attach_build
  version_number = requested_version
  number = requested_build

  version, build = without_changes do
    connect!
    app = find_app
    [find_unreleased!(app, version_number, BUILD_CHANGEABLE_STATES), find_build!(app, version_number, number)]
  end
  check_usable!(build)

  puts "いまのビルド: #{build_number(version) || 'なし'}"
  return puts("#{version_number} には、もうビルド #{number} が付いています。何も変えていません。") if version.build&.id == build.id

  attach!(version, build)
  puts "付けました: #{version_number} にビルド #{number}。審査には出していません。"
end

if $PROGRAM_NAME == __FILE__
  $stdout.sync = true
  attach_build
end
