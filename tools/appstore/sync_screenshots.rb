# App Store Connect のスクリーンショットを手元の内容に置き換える。
#
# fastlane の deliver は使わない。overwrite_screenshots がアップロード直後に
# 「反映されていない」と誤判定してリトライし、毎回二重に登録してしまうため。
# ここでは手元の確認 → 削除 → 反映待ち → アップロード → 検証を順番に行う。
#
#   bundle exec ruby tools/appstore/sync_screenshots.rb                # 置き換える
#   bundle exec ruby tools/appstore/sync_screenshots.rb --check        # 送れる状態かを調べるだけ
#   bundle exec ruby tools/appstore/sync_screenshots.rb --check-local  # 手元の画像だけを調べる（鍵は不要）
require 'digest/md5'
require 'spaceship'

APP_IDENTIFIER = 'com.basematch.app'.freeze
DISPLAY_TYPE = 'APP_IPHONE_67'.freeze

# ディレクトリ名と ASC のロケール名の対応。
LOCALE_DIRS = { 'ja' => 'ja', 'en-US' => 'en-US' }.freeze

# compose-screenshots.swift の出力の大きさ。透過のある画像は ASC に拒否される。
IMAGE_SIZE = [1320, 2868].freeze
MAX_IMAGES = 10
PNG_SIGNATURE = "\x89PNG\r\n\x1A\n".b.freeze
PNG_COLOR_TYPES_WITH_ALPHA = [4, 6].freeze

def screenshots_dir(locale)
  File.expand_path("../../fastlane/screenshots/#{LOCALE_DIRS.fetch(locale)}", __dir__)
end

def local_files(locale)
  Dir.glob(File.join(screenshots_dir(locale), '*.png')).sort
end

def image_problem(path)
  header = File.binread(path, 26).to_s
  return 'PNG として読めません' unless header.bytesize == 26 && header.start_with?(PNG_SIGNATURE)

  width, height, _depth, color_type = header.byteslice(16, 10).unpack('NNCC')
  return "大きさが #{width}x#{height} です（#{IMAGE_SIZE.join('x')} が必要）" unless [width, height] == IMAGE_SIZE

  '透過があります' if PNG_COLOR_TYPES_WITH_ALPHA.include?(color_type)
end

# 削除したあとに画像の不備で止まると、ストアの画像が無くなる。通信する前に全部確かめる。
def check_local_files!
  problems = LOCALE_DIRS.keys.flat_map do |locale|
    files = local_files(locale)
    puts "  [#{locale}] #{files.size}枚"
    next ["#{screenshots_dir(locale)} に PNG がありません。"] if files.empty?

    too_many = files.size > MAX_IMAGES ? ["[#{locale}] #{files.size}枚あります（#{MAX_IMAGES}枚まで）。"] : []
    too_many + files.filter_map do |path|
      problem = image_problem(path)
      "[#{locale}] #{File.basename(path)}: #{problem}" if problem
    end
  end
  abort("手元の画像に問題があるため、何も送らずに止めました。\n#{problems.join("\n")}") unless problems.empty?
end

def connect!
  Spaceship::ConnectAPI.token = Spaceship::ConnectAPI::Token.create(
    key_id: ENV.fetch('APP_STORE_CONNECT_KEY_ID'),
    issuer_id: ENV.fetch('APP_STORE_CONNECT_ISSUER_ID'),
    key: ENV.fetch('APP_STORE_CONNECT_API_KEY')
  )
end

def edit_version
  app = Spaceship::ConnectAPI::App.find(APP_IDENTIFIER) ||
    abort('アプリが見つかりません。鍵がこのアプリを扱えるかを確かめてください。')
  app.get_edit_app_store_version(platform: 'IOS') ||
    abort('編集できるバージョンがありません。審査中なら終わるのを待ち、無ければ ASC で作成してください。')
end

# 審査待ちの版も「編集できる版」として返るが、画像は変えられない。
def check_editable!(version)
  return unless version.app_version_state == Spaceship::ConnectAPI::AppStoreVersion::AppVersionState::WAITING_FOR_REVIEW

  abort('審査待ちのため変えられません。ASC で審査から取り下げるか、審査が終わるのを待ってください。')
end

# 言語が ASC に無いと、その言語だけ黙って飛ばされる。消す前に確かめる。
def check_locales!(version)
  missing = LOCALE_DIRS.keys - version.get_app_store_version_localizations.map(&:locale)
  abort("ASC に言語がありません: #{missing.join(', ')}。ASC で追加してください。") unless missing.empty?
end

def each_set(version)
  version.get_app_store_version_localizations.each do |loc|
    next unless LOCALE_DIRS.key?(loc.locale)

    set = loc.get_app_screenshot_sets.find { |s| s.screenshot_display_type == DISPLAY_TYPE }
    yield loc, set
  end
end

def print_current(version)
  each_set(version) do |loc, set|
    names = set.nil? ? [] : set.app_screenshots.map(&:file_name)
    puts "  [#{loc.locale}] #{names.size}枚 #{names.join(', ')}"
  end
end

def delete_all(version)
  each_set(version) do |loc, set|
    next if set.nil?

    shots = set.app_screenshots
    shots.each(&:delete!)
    puts "  [#{loc.locale}] 削除 #{shots.size} 件"
  end
end

# 削除は即座に反映されない。0 件になるまで待ってからアップロードする。
def wait_until_empty(version, timeout: 120)
  deadline = Time.now + timeout
  loop do
    remaining = 0
    each_set(edit_version) do |_loc, set|
      remaining += set.nil? ? 0 : set.app_screenshots.size
    end
    return true if remaining.zero?

    abort("削除の反映を #{timeout} 秒待ちましたが #{remaining} 件残っています。") if Time.now > deadline

    print "\r  反映待ち... 残り #{remaining} 件"
    sleep 5
  end
end

def upload_all(version)
  each_set(version) do |loc, set|
    set ||= loc.create_app_screenshot_set(attributes: {
      screenshotDisplayType: DISPLAY_TYPE
    })

    local_files(loc.locale).each do |path|
      print "  [#{loc.locale}] #{File.basename(path)} ... "
      set.upload_screenshot(path: path, wait_for_processing: true)
      puts 'OK'
    end
  end
end

# 送った直後は一覧に反映されていないことがあるため、一致するまで待つ。
def verify_uploaded(timeout: 120)
  deadline = Time.now + timeout
  loop do
    mismatches = []
    each_set(edit_version) do |loc, set|
      remote = (set.nil? ? [] : set.app_screenshots).map { |s| [s.file_name, s.source_file_checksum] }
      local = local_files(loc.locale).map { |path| [File.basename(path), Digest::MD5.file(path).hexdigest] }
      mismatches << "  [#{loc.locale}] 手元: #{local.map(&:first).join(', ')} / ASC: #{remote.map(&:first).join(', ')}" if remote != local
    end
    return if mismatches.empty?

    abort("\nASC の画像が手元と一致しません。もう一度実行してください。\n#{mismatches.join("\n")}") if Time.now > deadline

    sleep 5
  end
end

# GitHub Actions のログで、進み具合とエラーの順番が入れ替わらないようにする。
$stdout.sync = true

# 書き間違えたオプションを無視すると、調べるつもりで画像を消してしまう。
unknown = ARGV - ['--check', '--check-local']
abort("知らないオプションです: #{unknown.join(' ')}") unless unknown.empty?

puts '0. 手元の画像を確認'
check_local_files!
exit if ARGV.include?('--check-local')

connect!
version = edit_version
puts "バージョン: #{version.version_string} (#{version.app_version_state})"
check_editable!(version)
check_locales!(version)

if ARGV.include?('--check')
  puts "\nいま ASC にある画像"
  print_current(version)
  puts "\n送れる状態です。何も変えていません。"
  exit
end

puts "\n1. 既存のスクリーンショットを削除"
delete_all(version)

puts "\n2. 削除の反映を待つ"
wait_until_empty(version)
puts "\r  反映完了            "

puts "\n3. アップロード"
upload_all(edit_version)

puts "\n4. 検証"
verify_uploaded
puts "\n完了しました。枚数・並び順・中身が手元と一致しています。"
