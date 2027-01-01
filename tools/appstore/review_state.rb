# 審査への提出とサブスクの状態を調べる共通部分。ここでは何も変えない。
require_relative 'store_version'

SUBMISSION_STATE = Spaceship::ConnectAPI::ReviewSubmission::ReviewSubmissionState

# アプリが売る商品。AdFreeSubscription.productID と同じもの。
SUBSCRIPTION_ID = 'basematch.pro.monthly'.freeze
SUBSCRIPTION_APPROVED = 'APPROVED'.freeze

# 終わったと分かっている状態だけを除く。知らない状態が増えても、残っているものとして扱う。
def open_submissions(app)
  app.get_review_submissions(filter: { platform: PLATFORM })
     .reject { |s| s.state == SUBMISSION_STATE::COMPLETE }
end

# spaceship にはサブスクの型が無いため、応答をそのまま読む。
def subscription_state(app)
  response = Spaceship::ConnectAPI.client.tunes_request_client.get(
    "v1/apps/#{app.id}/subscriptionGroups", { include: 'subscriptions', limit: 200 }
  )
  subscription = (response.body['included'] || []).find do |item|
    item['type'] == 'subscriptions' && item.dig('attributes', 'productId') == SUBSCRIPTION_ID
  end
  subscription&.dig('attributes', 'state')
end
