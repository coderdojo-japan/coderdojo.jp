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

  # CI（ubuntu）には ImageMagick 7 の magick が無いので、magick の呼び出しは差し替えて、渡す引数を確かめる
  it '画像ごとに 1 枚、幅 640px 以下の webp を作るよう magick に渡し、取れない画像は飛ばす' do
    calls = []
    allow_any_instance_of(Object).to receive(:system) do |_, *args, **|
      calls << args
      File.write(args.last, 'webp')
    end

    expect { @rake['news:thumbnails'].invoke }.to output(/missing\.png/).to_stdout_from_any_process

    out = News.thumbnail_path(image)
    expect(calls).to match [['magick', anything, '-resize', '640x>', '-strip', '-quality', '80', out]]
    expect(Dir.children(dir.join('thumbs'))).to eq [File.basename(out)]
    expect(Net::HTTP).to have_received(:get_response).with(URI(image)).once
  end

  # 実際に webp ができるかは、magick がある手元で確かめる（rails news:thumbnails は手元で走らせる）
  it 'magick があれば、幅 640px 以下の webp ができる' do
    skip 'ImageMagick 7（magick）が無い' unless system('command -v magick > /dev/null')

    @rake['news:thumbnails'].invoke

    out = News.thumbnail_path(image)
    expect(File.binread(out, 12)).to start_with('RIFF').and end_with('WEBP')
    expect(`magick identify -format %w #{out}`.to_i).to be <= 640
  end

  it 'もう作った画像は、落とし直さない' do
    FileUtils.mkdir_p(dir.join('thumbs'))
    File.write(News.thumbnail_path(image), 'done')

    @rake['news:thumbnails'].invoke

    expect(Net::HTTP).not_to have_received(:get_response).with(URI(image))
  end
end
