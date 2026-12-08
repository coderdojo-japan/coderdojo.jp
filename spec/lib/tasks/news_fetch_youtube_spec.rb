require 'rails_helper'
require 'rake'

# DojoCon Japan・Coolest Projects Japan の YouTube チャンネルの動画をニュースに載せる。
# チャンネルの RSS は新しい 15 本までしか返さないので、RSS から外れた動画は前回の news.yml から引き継ぐ
RSpec.describe 'fetch_youtube_posts' do
  # NOTE: 登録簿を新しくしてから読む。共有のまま load_tasks を重ねると、
  #       他の spec が読んだタスクの中身まで重ねて登録され、1 回の invoke で
  #       タスクが 2 回以上走る（2026年10月23日）
  before(:all) do
    Rake.application = Rake::Application.new
    Rails.application.load_tasks
  end

  let(:feed)       { Rails.root.join('spec', 'fixtures', 'youtube_feed.xml').to_s }
  let(:empty_feed) { Rails.root.join('spec', 'fixtures', 'empty_youtube_feed.xml').to_s }

  # Shorts は RSS の link が /shorts/ID になる。URL は動画の ID から作り、ほかの動画と同じ形にそろえる
  it 'Shorts も止まらずに取り、URL を watch?v= の形にする' do
    shorts_feed = Rails.root.join('spec', 'fixtures', 'youtube_shorts_feed.xml').to_s
    expect(send(:fetch_youtube_posts, shorts_feed, 'テスト').first)
      .to include('url' => 'https://www.youtube.com/watch?v=AbCdEfGhIjK',
                  'image_url' => 'https://i.ytimg.com/vi/AbCdEfGhIjK/hqdefault.jpg')
  end

  it 'チャンネルの RSS（Atom）から、動画の URL・題名・公開日時（JST）・サムネイル・チャンネル名を取る' do
    expect(send(:fetch_youtube_posts, feed, 'Coolest Projects Japan')).to eq [{
      'url'          => 'https://www.youtube.com/watch?v=Jbm3Fe7GhzA',
      'title'        => 'Digest - Coolest Projects Japan 2026',
      'published_at' => '2026-04-30T06:45:28+09:00',
      'image_url'    => 'https://i.ytimg.com/vi/Jbm3Fe7GhzA/hqdefault.jpg',
      'channel'      => 'Coolest Projects Japan'
    }]
  end

  it '動画が 0 件なら止める（合計の 1 割の下限をくぐって、そのチャンネルの動画が DB から消えないように）' do
    expect { send(:fetch_youtube_posts, empty_feed, 'Coolest Projects Japan') }
      .to raise_error(/YouTube（Coolest Projects Japan）.*0 件/)
  end
end

RSpec.describe 'carry_over_youtube_posts' do
  before(:all) do
    Rake.application = Rake::Application.new
    Rails.application.load_tasks
  end

  let(:old_video)   { { 'id' => 1, 'url' => 'https://www.youtube.com/watch?v=OLD', 'title' => '古い動画', 'published_at' => '2016-10-11T09:00:00+09:00' } }
  let(:new_video)   { { 'id' => 2, 'url' => 'https://www.youtube.com/watch?v=NEW', 'title' => '新しい動画', 'published_at' => '2026-11-13T18:00:00+09:00' } }
  let(:news_post)   { { 'id' => 3, 'url' => 'https://news.coderdojo.jp/2026/12/05/dojoletter', 'title' => 'DojoLetter', 'published_at' => '2026-12-05T22:09:53+09:00' } }

  it 'RSS から外れた動画は、前回の news.yml から引き継ぐ（id は付け直すので外す）' do
    fetched = [new_video.except('id').merge('title' => '新しい動画（題名を直した）')]

    expect(send(:carry_over_youtube_posts, [old_video, new_video, news_post], fetched))
      .to eq [old_video.except('id')]
  end

  it 'YouTube 以外の記事は引き継がない（その取得元から消えた記事は消える）' do
    expect(send(:carry_over_youtube_posts, [news_post], [])).to eq []
  end
end

# news.yml に書き出す 1 件。書き出すキーを決め打ちしているので、足したキー（channel）を落とすと
# 毎日の news:fetch で消え、トップページの動画がチャンネルを見分けられなくなる
RSpec.describe 'news_yaml_entry' do
  before(:all) do
    Rake.application = Rake::Application.new
    Rails.application.load_tasks
  end

  it 'id・url・title・published_at・image_url・channel をこの順に書き、無いキーは書かない' do
    item = { 'channel' => 'DojoCon Japan', 'title' => '動画', 'url' => 'https://www.youtube.com/watch?v=a',
             'published_at' => '2026-11-13T18:00:00+09:00', 'id' => 1, 'image_url' => nil, 'extra' => 'x' }

    entry = send(:news_yaml_entry, item)
    expect(entry.keys).to eq %w[id url title published_at channel]
    expect(entry['channel']).to eq 'DojoCon Japan'
  end
end
