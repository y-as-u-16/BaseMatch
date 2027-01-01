require 'digest/md5'
require 'json'
require 'openssl'
require 'spaceship'

# App Store Connect の代わりに応答し、書き換えを記録する。fastlane の処理は本物を通す。
class FakeStore
  ROOT = File.expand_path('../../..', __dir__)
  TEXT_FILES = {
    'description' => 'description', 'keywords' => 'keywords', 'whatsNew' => 'release_notes',
    'supportUrl' => 'support_url', 'marketingUrl' => 'marketing_url'
  }.freeze

  attr_accessor :versions, :builds, :attached, :submissions, :subscription, :texts, :images, :failures, :on_write
  attr_reader :writes

  def initialize
    @versions = { '2.3.0' => 'READY_FOR_DISTRIBUTION', '2.4.0' => 'PREPARE_FOR_SUBMISSION' }
    @builds = { '45' => build('2.4.0'), '44' => build('2.4.0'), '30' => build('2.3.0') }
    @attached = { '2.3.0' => '30', '2.4.0' => '45' }
    @submissions = { 'old' => { state: 'COMPLETE', items: [] } }
    @subscription = 'APPROVED'
    @texts = %w[ja en-US].to_h { |locale| [locale, local_texts(locale)] }
    @images = %w[ja en-US].to_h { |locale| [locale, local_images(locale)] }
    @failures = {}
    @writes = []
  end

  def build(version, **attributes)
    { version: version, processingState: 'VALID', expired: false, usesNonExemptEncryption: false }.merge(attributes)
  end

  def respond(method, url, body)
    path = url.path.delete_prefix('/v1/')
    query = URI.decode_www_form(url.query.to_s).to_h
    writes << "#{method} #{path}" unless method == :get
    failure = failures["#{method} #{path}"]
    return failure if failure.is_a?(Array)
    raise failure if failure

    status, reply = method == :get ? [200, read(path, query)] : write(method, path, JSON.parse(body))
    on_write&.call("#{method} #{path}") unless method == :get
    [status, reply]
  end

  private

  def read(path, query)
    case path
    when 'apps' then { data: [resource('apps', 'app', bundleId: APP_IDENTIFIER)] }
    when 'apps/app/appStoreVersions' then version_list(query['filter[appVersionState]'])
    when %r{\AappStoreVersions/([\d.]+)\z} then with_included([version($1)]).then { |r| r.merge(data: r[:data].first) }
    when 'builds' then build_list(query['filter[version]'])
    when 'apps/app/reviewSubmissions'
      { data: submissions.map { |id, s| resource('reviewSubmissions', id, state: s[:state]) } }
    when %r{\AreviewSubmissions/(.+)/items\z} then item_list(submissions.fetch($1)[:items])
    when 'apps/app/subscriptionGroups' then subscription_groups
    when %r{\AappStoreVersions/[\d.]+/appStoreVersionLocalizations\z}
      { data: texts.map { |locale, attributes| resource('appStoreVersionLocalizations', locale, attributes.merge('locale' => locale)) } }
    when %r{\AappStoreVersionLocalizations/(.+)/appScreenshotSets\z} then image_sets($1)
    else raise "用意していない通信です: #{path}"
    end
  end

  def write(method, path, body)
    data = body.fetch('data')
    case "#{method} #{path}"
    when 'post appStoreVersions'
      number = data['attributes'].fetch('versionString')
      versions[number] = 'PREPARE_FOR_SUBMISSION'
      [201, { data: version(number) }]
    when %r{\Apatch appStoreVersions/([\d.]+)\z}
      attached[$1] = data.dig('relationships', 'build', 'data', 'id')
      [200, { data: version($1) }]
    when 'post reviewSubmissions'
      return conflict('There is already an open submission') if submissions.any? { |_, s| s[:state] == 'READY_FOR_REVIEW' }

      submissions['new'] = { state: 'READY_FOR_REVIEW', items: [] }
      [201, { data: resource('reviewSubmissions', 'new', state: 'READY_FOR_REVIEW') }]
    when 'post reviewSubmissionItems'
      number = data.dig('relationships', 'appStoreVersion', 'data', 'id')
      submissions.fetch(data.dig('relationships', 'reviewSubmission', 'data', 'id'))[:items] << number
      versions[number] = 'READY_FOR_REVIEW'
      [201, { data: resource('reviewSubmissionItems', number, state: 'READY_FOR_REVIEW') }]
    when %r{\Apatch reviewSubmissions/(.+)\z}
      raise "提出ではない書き換えです: #{data}" unless data['attributes'] == { 'submitted' => true }

      submission = submissions.fetch($1)
      submission[:state] = 'WAITING_FOR_REVIEW'
      submission[:items].each { |number| versions[number] = 'WAITING_FOR_REVIEW' }
      [200, { data: resource('reviewSubmissions', $1, state: 'WAITING_FOR_REVIEW') }]
    else raise "用意していない書き換えです: #{method} #{path}"
    end
  end

  def resource(type, id, attributes, relationships = {})
    links = relationships.transform_values { |type_and_id| { data: type_and_id && { type: type_and_id[0], id: type_and_id[1] } } }
    { type: type, id: id, attributes: attributes, relationships: links }
  end

  def version(number)
    attributes = { versionString: number, appVersionState: versions.fetch(number), platform: 'IOS', releaseType: 'AFTER_APPROVAL' }
    resource('appStoreVersions', number, attributes, build: attached[number] && ['builds', attached[number]])
  end

  def with_included(data)
    { data: data, included: builds.map { |number, b| resource('builds', number, b.except(:version).merge(version: number)) } }
  end

  def version_list(states)
    numbers = versions.keys.select { |number| states.nil? || states.split(',').include?(versions[number]) }
    with_included(numbers.map { |number| version(number) })
  end

  def build_list(number)
    found = builds.slice(number)
    { data: found.map { |id, b| resource('builds', id, b.merge(version: id), preReleaseVersion: ['preReleaseVersions', b[:version]]) },
      included: found.values.map { |b| resource('preReleaseVersions', b[:version], version: b[:version], platform: 'IOS') } }
  end

  def item_list(items)
    apps = items.select { |id| versions.key?(id) }
    { data: items.map { |id| resource('reviewSubmissionItems', id, {}, appStoreVersion: (['appStoreVersions', id] if versions.key?(id))) },
      included: apps.map { |id| version(id) } }
  end

  def subscription_groups
    return { data: [] } if subscription.nil?

    { data: [resource('subscriptionGroups', 'group', {})],
      included: [resource('subscriptions', 'sub', productId: 'basematch.pro.monthly', state: subscription)] }
  end

  def image_sets(locale)
    shots = images.fetch(locale)
    return { data: [] } if shots.empty?

    links = { appScreenshots: { data: shots.map { |s| { type: 'appScreenshots', id: s[:fileName] } } } }
    { data: [resource('appScreenshotSets', locale, screenshotDisplayType: 'APP_IPHONE_67').merge(relationships: links)],
      included: shots.map { |s| resource('appScreenshots', s[:fileName], s) } }
  end

  def conflict(title)
    [409, { errors: [{ status: '409', title: title }] }]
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
