require 'rails_helper'

# ActionCable を使っていない（app/channels も consumer も無い）ので、/cable を開けない。
# rails/all は mount_path を "/cable" にして WebSocket の入口を自動で作り、
# WebSocket の実装（websocket-driver）の脆弱性が外から届く経路になっていた
RSpec.describe 'ActionCable の入口', type: :request do
  # 応答の 404 は見ない。テスト環境ではリクエストに Origin が無く、/cable が開いていても
  # ActionCable 自身が 404 を返すので、設定の戻りを捕まえられない
  it '/cable のルートを作らない' do
    expect(Rails.application.routes.routes.map { it.app.app }).not_to include(ActionCable.server)
  end
end
