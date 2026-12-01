require 'rails_helper'
require 'rake'

# news:thumbnails は、db/news.yml の画像を落として public/news/thumbs/ に小さい webp を作る（要 ImageMagick）
RSpec.describe 'news:thumbnails' do
  before(:all) do
    @rake = Rake::Application.new
    Rake.application = @rake
    Rake.application.rake_require 'tasks/news'
    Rake::Task.define_task(:environment)
  end

  let(:dir)     { Rails.root.join('tmp', 'spec-news-thumbs') }
  let(:yaml)    { dir.join('news.yml') }
  let(:image)   { 'https://news.coderdojo.jp/wp-content/uploads/a.png' }
  let(:missing) { 'https://news.coderdojo.jp/wp-content/uploads/missing.png' }
  let(:png)     { Rails.root.join('public', 'podcasts', '36.png').binread }

  before do
    FileUtils.rm_rf(dir)
    FileUtils.mkdir_p(dir)
    File.write(yaml, [{ 'url' => 'https://example.com/1', 'image_url' => image },
                      { 'url' => 'https://example.com/2', 'image_url' => image },
                      { 'url' => 'https://example.com/3', 'image_url' => missing },
                      { 'url' => 'https://example.com/4' }].to_yaml)
    stub_const('NEWS_YAML_PATH', yaml.to_s)
    stub_const('News::THUMBS_DIR', dir.join('thumbs').to_s)
    ok = Net::HTTPOK.new("1.1", "200", "OK")
    allow(ok).to receive(:body).and_return(png)
    allow(Net::HTTP).to receive(:get_response) { |uri| uri.to_s == image ? ok : Net::HTTPNotFound.new("1.1", "404", "Not Found") }
    @rake['news:thumbnails'].reenable
  end

  after { FileUtils.rm_rf(dir) }

  it '画像ごとに 1 枚、幅 640px 以下の webp を作り、取れない画像は飛ばす' do
    expect { @rake['news:thumbnails'].invoke }.to output(/missing\.png/).to_stdout_from_any_process

    out = News.thumbnail_path(image)
    expect(File.binread(out, 12)).to start_with('RIFF').and end_with('WEBP')
    expect(`magick identify -format %w #{out}`.to_i).to be <= 640
    expect(Dir.children(dir.join('thumbs'))).to eq [File.basename(out)]
    expect(Net::HTTP).to have_received(:get_response).with(URI(image)).once
  end

  it 'もう作った画像は、落とし直さない' do
    FileUtils.mkdir_p(dir.join('thumbs'))
    File.write(News.thumbnail_path(image), 'done')

    @rake['news:thumbnails'].invoke

    expect(Net::HTTP).not_to have_received(:get_response).with(URI(image))
  end
end
