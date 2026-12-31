require 'spaceship'

APP_IDENTIFIER = 'com.basematch.app'.freeze

def connect!
  Spaceship::ConnectAPI.token = Spaceship::ConnectAPI::Token.create(
    key_id: ENV.fetch('APP_STORE_CONNECT_KEY_ID'),
    issuer_id: ENV.fetch('APP_STORE_CONNECT_ISSUER_ID'),
    key: ENV.fetch('APP_STORE_CONNECT_API_KEY')
  )
end

def find_app
  Spaceship::ConnectAPI::App.find(APP_IDENTIFIER) ||
    abort('アプリが見つかりません。鍵がこのアプリを扱えるかを確かめてください。')
end
