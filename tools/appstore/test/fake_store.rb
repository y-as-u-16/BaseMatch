require 'digest/md5'
require 'json'
require 'openssl'
require 'spaceship'

# App Store Connect の代わりに応答し、書き換えを記録する。fastlane の処理は本物を通す。
# 本物と同じく、ID は番号と別の値にし、関連は include で頼まれた分だけ返す。
class FakeStore
  ROOT = File.expand_path('../../..', __dir__)
  TEXT_FILES = {
    'description' => 'description', 'keywords' => 'keywords', 'whatsNew' => 'release_notes',
    'supportUrl' => 'support_url', 'marketingUrl' => 'marketing_url', 'promotionalText' => 'promotional_text'
  }.freeze

  attr_accessor :versions, :builds, :attached, :submissions, :subscriptions, :texts, :images, :failures,
                :on_write, :stale_reads
  attr_reader :writes

  def initialize
    @versions = { '2.3.0' => 'READY_FOR_DISTRIBUTION', '2.4.0' => 'PREPARE_FOR_SUBMISSION' }
    @builds = { '45' => build('2.4.0'), '44' => build('2.4.0'), '30' => build('2.3.0') }
    @attached = { '2.3.0' => '30', '2.4.0' => '45' }
    @submissions = { 'old' => { state: 'COMPLETE', items: [] } }
    @subscriptions = { 'basematch.pro.monthly' => 'APPROVED' }
    @texts = %w[ja en-US].to_h { |locale| [locale, local_texts(locale)] }
    @images = %w[ja en-US].to_h { |locale| [locale, local_images(locale)] }
    @failures = {}
    @writes = []
    # 書き換えたあと、版を読んでも古い内容が返る回数。
    @stale_reads = 0
  end

  def build(version, **attributes)
    { version: version, processingState: 'VALID', expired: false, usesNonExemptEncryption: false }.merge(attributes)
  end

  def respond(method, url, body)
    path = url.path.delete_prefix('/v1/')
    request = "#{method} #{path}"
    writes << request unless method == :get
    failure = failures[request]
    return failure if failure.is_a?(Array)
    raise failure if failure
    return [200, read(path, URI.decode_www_form(url.query.to_s).to_h)] if method == :get

    @before_write = [versions.dup, attached.dup, stale_reads]
    reply = write(request, JSON.parse(body).fetch('data'))
    on_write&.call(request) || reply
  end

  private

  def read(path, query)
    data = read_data(path, query)
    included = []
    { data: with_includes(data, query['include'].to_s.split(','), included), included: included }
  end

  def read_data(path, query)
    case path
    when 'apps' then [resource('apps', 'app', bundleId: APP_IDENTIFIER)]
    when 'apps/app/appStoreVersions'
      states = query['filter[appVersionState]']&.split(',')
      versions.keys.select { |number| states.nil? || states.include?(versions[number]) }.map { |number| version(number) }
    when %r{\AappStoreVersions/ver-([\d.]+)\z} then reread_version($1)
    when 'builds' then builds.slice(query['filter[version]']).keys.map { |number| build_resource(number) }
    when 'apps/app/reviewSubmissions' then submissions.map { |id, s| resource('reviewSubmissions', id, state: s[:state]) }
    when %r{\AreviewSubmissions/(.+)/items\z} then submissions.fetch($1)[:items].map { |item| item_resource(item) }
    when 'apps/app/subscriptionGroups' then subscription_groups
    when %r{\AappStoreVersions/ver-[\d.]+/appStoreVersionLocalizations\z}
      texts.map { |locale, attributes| resource('appStoreVersionLocalizations', locale, attributes.merge('locale' => locale)) }
    when %r{\AappStoreVersionLocalizations/(.+)/appScreenshotSets\z} then image_sets($1)
    else raise "用意していない通信です: #{path}"
    end
  end

  def write(request, data)
    case request
    when 'post appStoreVersions'
      number = data['attributes'].fetch('versionString')
      versions[number] = 'PREPARE_FOR_SUBMISSION'
      [201, reply(version(number))]
    when %r{\Apatch appStoreVersions/ver-([\d.]+)\z}
      attached[$1] = builds.keys.find { |number| "build-#{number}" == related_id(data, 'build') } ||
                     (return refused('ビルドがありません'))
      [200, reply(version($1))]
    when 'post reviewSubmissions'
      return refused('下書きがすでにあります') if submissions.any? { |_, s| s[:state] == 'READY_FOR_REVIEW' }

      submissions['new'] = { state: 'READY_FOR_REVIEW', items: [] }
      [201, reply(resource('reviewSubmissions', 'new', state: 'READY_FOR_REVIEW'))]
    when 'post reviewSubmissionItems' then add_item(data)
    when %r{\Apatch reviewSubmissions/(.+)\z} then submit($1, data)
    else raise "用意していない書き換えです: #{request}"
    end
  end

  def add_item(data)
    number = versions.keys.find { |n| "ver-#{n}" == related_id(data, 'appStoreVersion') }
    items = submissions.fetch(related_id(data, 'reviewSubmission'))[:items]
    return refused('入れられない版です') if number.nil? || items.include?(number)

    items << number
    versions[number] = 'READY_FOR_REVIEW'
    [201, reply(item_resource(number))]
  end

  def submit(id, data)
    raise "提出ではない書き換えです: #{data}" unless data['attributes'] == { 'submitted' => true }

    submission = submissions.fetch(id)
    return refused('提出できない状態です') unless submission[:state] == 'READY_FOR_REVIEW'

    submission[:state] = 'WAITING_FOR_REVIEW'
    submission[:items].each { |number| versions[number] = 'WAITING_FOR_REVIEW' if versions.key?(number) }
    [200, reply(resource('reviewSubmissions', id, state: 'WAITING_FOR_REVIEW'))]
  end

  def related_id(data, name)
    data.dig('relationships', name, 'data', 'id')
  end

  # 関連は、つながった先の resource そのものを持たせておき、応答にするときに参照へ変える。
  def resource(type, id, attributes, relationships = {})
    { type: type, id: id, attributes: attributes, relationships: relationships }
  end

  def with_includes(data, names, included)
    return data.map { |item| with_includes(item, names, included) } if data.is_a?(Array)

    links = data[:relationships].to_h do |name, related|
      next [name, {}] unless names.include?(name.to_s)

      included.concat([related].flatten.compact.map { |item| with_includes(item, [], included) })
      reference = ->(item) { item&.slice(:type, :id) }
      [name, { data: related.is_a?(Array) ? related.map(&reference) : reference.call(related) }]
    end
    data.merge(relationships: links)
  end

  def reply(data)
    { data: with_includes(data, [], []) }
  end

  def refused(title)
    [409, { errors: [{ status: '409', title: title }] }]
  end

  def version(number, states = versions, builds_by_version = attached)
    attributes = { versionString: number, appVersionState: states.fetch(number), platform: 'IOS', releaseType: 'AFTER_APPROVAL' }
    build_number = builds_by_version[number]
    resource('appStoreVersions', "ver-#{number}", attributes, build: build_number && build_resource(build_number))
  end

  def reread_version(number)
    states, builds_by_version, remaining = @before_write
    return version(number) unless remaining&.positive?

    @before_write[2] -= 1
    version(number, states, builds_by_version)
  end

  def build_resource(number)
    build = builds.fetch(number)
    release = resource('preReleaseVersions', "pre-#{build[:version]}", version: build[:version], platform: 'IOS')
    resource('builds', "build-#{number}", build.merge(version: number), preReleaseVersion: release)
  end

  def item_resource(item)
    state = item == 'removed' ? 'REMOVED' : 'READY_FOR_REVIEW'
    resource('reviewSubmissionItems', "item-#{item}", { state: state }, appStoreVersion: (version(item) if versions.key?(item)))
  end

  def subscription_groups
    return [] if subscriptions.empty?

    items = subscriptions.map { |id, state| resource('subscriptions', "sub-#{id}", productId: id, state: state) }
    [resource('subscriptionGroups', 'group', {}, subscriptions: items)]
  end

  def image_sets(locale)
    shots = images.fetch(locale).map { |shot| resource('appScreenshots', "#{locale}-#{shot[:fileName]}", shot) }
    shots.empty? ? [] : [resource('appScreenshotSets', locale, { screenshotDisplayType: 'APP_IPHONE_67' }, appScreenshots: shots)]
  end

  def local_texts(locale)
    TEXT_FILES.transform_values { |name| File.read("#{ROOT}/fastlane/metadata/#{locale}/#{name}.txt", encoding: 'UTF-8').strip }
  end

  def local_images(locale)
    Dir.glob("#{ROOT}/fastlane/screenshots/#{locale}/*.png").sort.map do |path|
      { fileName: File.basename(path), sourceFileChecksum: Digest::MD5.file(path).hexdigest, assetDeliveryState: { state: 'COMPLETE' } }
    end
  end

  class << self
    attr_accessor :current
  end

  class Adapter < Faraday::Adapter
    def call(env)
      super
      status, body = FakeStore.current.respond(env.method, env.url, env.body)
      save_response(env, status, JSON.generate(body), { 'Content-Type' => 'application/json' })
      @app.call(env)
    end
  end

  Faraday::Adapter.register_middleware(fake_store: Adapter)
  Faraday.default_adapter = :fake_store
  # fastlane は、断られた通信を 3 秒ずつ待って送り直す。
  Spaceship::Client.define_method(:sleep) { |_seconds| }
end
