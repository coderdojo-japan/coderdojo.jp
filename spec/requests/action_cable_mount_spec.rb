require 'rails_helper'

# ActionCable を使っていない（app/channels も consumer も無い）ので、/cable を開けない。
# rails/all は mount_path を "/cable" にして WebSocket の入口を自動で作り、
# WebSocket の実装（websocket-driver）の脆弱性が外から届く経路になっていた
RSpec.describe 'ActionCable の入口', type: :request do
  it '/cable への WebSocket の接続を受け付けない' do
    get '/cable', headers: {
      'Connection' => 'Upgrade',
      'Upgrade' => 'websocket',
      'Sec-WebSocket-Version' => '13',
      'Sec-WebSocket-Key' => 'dGhlIHNhbXBsZSBub25jZQ=='
    }

    expect(Rails.application.routes.routes.map { it.app.app }).not_to include(ActionCable.server)
    expect(response).to have_http_status(:not_found)
  end
end
