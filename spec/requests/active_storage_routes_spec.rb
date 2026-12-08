require 'rails_helper'

# Active Storage を使っていない（添付ファイルも active_storage_* のテーブルも無い）ので、入口を開けない。
# rails/all は /rails/active_storage/* の入口を自動で作り、直接アップロードの POST は
# CSRF の検査を通るとテーブルが無いので 500 になっていた
RSpec.describe 'Active Storage の入口', type: :request do
  it '直接アップロードの入口を作らない' do
    post '/rails/active_storage/direct_uploads', params: {
      blob: { filename: 'a.txt', byte_size: 1, checksum: 'AAAAAAAAAAAAAAAAAAAAAA==', content_type: 'text/plain' }
    }, as: :json

    expect(Rails.application.routes.routes.map(&:path).map(&:spec).map(&:to_s)).to all(satisfy { !it.start_with?('/rails/active_storage') })
    expect(response).to have_http_status(:not_found)
  end
end
