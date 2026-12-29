require 'rails_helper'

RSpec.describe 'config/sitemap.rb', type: :request do
  let(:paths) do
    dir = Rails.root.join('tmp', "sitemap-spec-#{Process.pid}")

    SitemapGenerator::Sitemap.public_path = "#{dir}/"
    SitemapGenerator::Sitemap.compress    = false
    SitemapGenerator::Sitemap.verbose     = false
    load Rails.root.join('config/sitemap.rb')

    urls = File.read(dir.join('sitemap.xml')).scan(%r{<loc>([^<]+)</loc>}).flatten
    urls.map { |url| URI(url).request_uri }
  ensure
    FileUtils.rm_rf(dir)
  end

  # Search Console は、サイトマップに転送される URL があると
  # 「ページにリダイレクトがあります」として登録しない
  it 'サイトマップに載せる URL は、どれも転送されない' do
    expect(paths).not_to be_empty

    redirects = paths.filter_map do |path|
      get path
      "#{path} -> #{response.location}" if response.redirect?
    end
    expect(redirects).to eq []
  end

  it '記録用ページ（_ で始まる docs）は、元の URL も転送先の URL も載せない' do
    expect(paths.grep(%r{\A/docs/_|\A/calendars?/|\A/thanks\z})).to eq []
  end
end
