require 'rails_helper'

# アクセス解析は GA4（gtag.js）を直接読む。以前は Universal Analytics の analytics.js を読み、
# そこから GA4 の gtag.js が読まれていた（UA は 2024 年 7 月にデータの処理を終えている）
RSpec.describe 'application.js のアクセス解析' do
  let(:source) { Rails.application.assets.find_asset('application.js').to_s }

  it 'GA4 の gtag.js を、測定 ID を付けて読む' do
    expect(source).to include('https://www.googletagmanager.com/gtag/js?id=G-X2Q1GG9PYT')
    expect(source).to include("gtag('config', 'G-X2Q1GG9PYT')")
  end

  it 'Universal Analytics の analytics.js を読まない' do
    expect(source).not_to include('google-analytics.com/analytics.js')
    expect(source).not_to include('UA-62337761-1')
  end

end

RSpec.describe 'アクセス解析の CSP', type: :request do
  it 'gtag.js は許し、analytics.js は許さない' do
    get root_path
    script_src = response.headers['Content-Security-Policy'][/script-src ([^;]+)/, 1].split

    expect(script_src).to include('https://www.googletagmanager.com')
    expect(script_src).not_to include('https://www.google-analytics.com/analytics.js')
  end
end
