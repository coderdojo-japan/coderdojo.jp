require 'rails_helper'
require 'rake'

# news.coderdojo.jp の取得に失敗したまま空で返すと、news:fetch が db/news.yml を上書きし、
# デプロイ時の news:upsert が DB から記事を消してしまう（2026年10月22日に 120 件が消えた）
RSpec.describe 'fetch_dojo_news_posts' do
  # NOTE: 登録簿を新しくしてから読む。共有のまま load_tasks を重ねると、
  #       他の spec が読んだタスクの中身まで重ねて登録され、1 回の invoke で
  #       タスクが 2 回以上走る（2026年10月23日）
  before(:all) do
    Rake.application = Rake::Application.new
    Rails.application.load_tasks
  end

  let(:endpoint) { 'https://news.example.com/wp-json/wp/v2/posts' }

  def wp_response(posts, total_pages:)
    response = Net::HTTPOK.new('1.1', '200', 'OK')
    allow(response).to receive(:body).and_return(posts.to_json)
    response['X-WP-TotalPages'] = total_pages.to_s
    response
  end

  def wp_post(id)
    { 'link' => "https://news.example.com/#{id}", 'title' => { 'rendered' => "記事 #{id}" }, 'date_gmt' => '2026-10-01T00:00:00' }
  end

  it 'API が失敗した時は、空で返さずに例外を出す' do
    allow(Net::HTTP).to receive(:get_response).and_return(Net::HTTPServiceUnavailable.new('1.1', '503', 'Service Unavailable'))

    expect { send(:fetch_dojo_news_posts, endpoint) }.to raise_error(/503/)
  end

  it '全ページの記事を集め、最後のページの次は取りに行かない' do
    allow(Net::HTTP).to receive(:get_response) do |uri|
      page = URI.decode_www_form(uri.query).to_h['page'].to_i
      raise "ページ #{page} は存在しない" if page > 2

      wp_response([wp_post(page)], total_pages: 2)
    end

    expect(send(:fetch_dojo_news_posts, endpoint).map { it['title'] }).to eq ['記事 1', '記事 2']
  end

  it 'アイキャッチ画像の URL を image_url に入れる（中くらいの大きさを優先し、無い記事は nil）' do
    with_image = wp_post(1).merge('_embedded' => { 'wp:featuredmedia' => [{
      'source_url'    => 'https://news.example.com/full.png',
      'media_details' => { 'sizes' => { 'medium_large' => { 'source_url' => 'https://news.example.com/768.png' } } }
    }] })
    full_only = wp_post(2).merge('_embedded' => { 'wp:featuredmedia' => [{ 'source_url' => 'https://news.example.com/only.png' }] })
    allow(Net::HTTP).to receive(:get_response) do |uri|
      expect(URI.decode_www_form(uri.query).to_h['_embed']).to eq 'wp:featuredmedia'
      wp_response([with_image, full_only, wp_post(3)], total_pages: 1)
    end

    expect(send(:fetch_dojo_news_posts, endpoint).map { it['image_url'] })
      .to eq ['https://news.example.com/768.png', 'https://news.example.com/only.png', nil]
  end
end

RSpec.describe 'fetch_og_image' do
  before(:all) do
    Rake.application = Rake::Application.new
    Rails.application.load_tasks
  end

  it '記事のページの og:image を返す（&amp; は & に戻す）' do
    html = %(<html><head><meta property="og:image" content="https://img.example.com/a.png?w=1&amp;h=2" /></head></html>)
    response = Net::HTTPOK.new('1.1', '200', 'OK')
    allow(response).to receive(:body).and_return(html)
    allow(Net::HTTP).to receive(:get_response).and_return(response)

    expect(send(:fetch_og_image, 'https://prtimes.example.com/1')).to eq 'https://img.example.com/a.png?w=1&h=2'
  end

  it 'ページを取れない時は、記事の取り込みを止めずに nil を返す（画像が無くてもカードは出せる）' do
    allow(Net::HTTP).to receive(:get_response).and_return(Net::HTTPServiceUnavailable.new('1.1', '503', 'Service Unavailable'))

    expect(send(:fetch_og_image, 'https://prtimes.example.com/1')).to be_nil
  end

  [Net::OpenTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED].each do |error|
    it "通信の例外（#{error}）でも、記事の取り込みを止めずに nil を返す" do
      allow(Net::HTTP).to receive(:get_response).and_raise(error)

      expect(send(:fetch_og_image, 'https://prtimes.example.com/1')).to be_nil
    end
  end
end

RSpec.describe 'og_image_for' do
  before(:all) do
    Rake.application = Rake::Application.new
    Rails.application.load_tasks
  end

  it '前回の news.yml に画像があれば、取り直さずに引き継ぐ（取れない日に画像が消えないように）' do
    expect(Net::HTTP).not_to receive(:get_response)

    expect(send(:og_image_for, 'https://prtimes.example.com/1', { 'https://prtimes.example.com/1' => 'https://img.example.com/old.png' }))
      .to eq 'https://img.example.com/old.png'
  end

  it '前回の画像が無い記事だけ、記事のページから取る' do
    allow(self).to receive(:fetch_og_image).with('https://prtimes.example.com/2') { 'https://img.example.com/new.png' }

    expect(send(:og_image_for, 'https://prtimes.example.com/2', {})).to eq 'https://img.example.com/new.png'
  end
end
