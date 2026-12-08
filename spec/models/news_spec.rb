require 'rails_helper'

RSpec.describe News, type: :model do
  describe '#card_image（一覧のカードの画像）' do
    it 'image_url があれば、それを返す' do
      expect(build(:news, image_url: 'https://news.coderdojo.jp/a.png').card_image).to eq 'https://news.coderdojo.jp/a.png'
    end

    it 'image_url を手元に落とした画像（rails news:thumbnails）があれば、そちらを返す' do
      news  = build(:news, image_url: 'https://news.coderdojo.jp/a.png')
      thumb = News.thumbnail_path('https://news.coderdojo.jp/a.png')
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(thumb) { true }

      expect(thumb).to match %r{\Apublic/news/thumbs/\h{16}\.webp\z}
      expect(news.card_image).to eq thumb.delete_prefix('public')
    end

    it 'ポッドキャストの回は、その回の一覧用の画像を返す' do
      news = build(:news, url: 'https://coderdojo.jp/podcasts/36', image_url: nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with('public/podcasts/thumbs/36.webp') { true }

      expect(news.card_image).to eq '/podcasts/thumbs/36.webp'
    end

    it 'どちらも無ければ nil' do
      expect(build(:news, image_url: nil).card_image).to be_nil
    end
  end

  describe '#card_placeholder（画像の無いカードに出す文字）' do
    it 'DojoLetter は号数を出す' do
      expect(build(:news, title: 'DojoLetter Vol.102 2026年09月号').card_placeholder).to eq 'DojoLetter Vol.102'
    end

    it 'ほかは日付を出す' do
      expect(build(:news, title: 'お知らせ', published_at: Time.zone.parse('2026-12-01 10:00')).card_placeholder).to eq '12/01'
    end
  end

  describe '#card_label（押すと何が開くかを示すカードの札）' do
    {
      'https://www.youtube.com/watch?v=Jbm3Fe7GhzA'                     => 'YouTube で見る',
      'https://prtimes.jp/main/html/rd/p/000000001.000038935.html'      => 'PR TIMES で読む',
      'https://coderdojo.jp/podcasts/36'                                => 'DojoCast で聴く',
      'https://news.coderdojo.jp/2026/12/05/dojoletter/'                => 'ニュースを読む',
    }.each do |url, label|
      it "#{url} は「#{label}」" do
        expect(build(:news, url: url).card_label).to eq label
      end
    end

    it 'どれにも当たらない URL は札を出さない' do
      expect(build(:news, url: 'https://example.com/article').card_label).to be_nil
    end
  end

  describe 'バリデーション' do
    let(:news) { build(:news) }

    describe 'title' do
      it 'タイトルが空の場合は無効になる' do
        news.title = nil
        expect(news).not_to be_valid
        expect(news.errors[:title]).not_to be_empty
      end

      it 'タイトルが正しく設定されている場合は有効になる' do
        news.title = '有効なタイトル'
        expect(news).to be_valid
      end
    end

    describe 'url' do
      context '無効な場合' do
        it 'URL が空の場合は無効になる' do
          news.url = nil
          expect(news).not_to be_valid
          expect(news.errors[:url]).not_to be_empty
        end

        it 'URL が重複している場合は無効になる' do
          create(:news, url: 'https://example.com/test')
          duplicate_news = build(:news, url: 'https://example.com/test')
          expect(duplicate_news).not_to be_valid
          expect(duplicate_news.errors[:url]).not_to be_empty
        end

        it 'URL形式でない場合は無効になる' do
          news.url = 'invalid-url'
          expect(news).not_to be_valid
          expect(news.errors[:url]).not_to be_empty
        end
      end

      context '有効な場合' do
        it 'HTTPSを許可する' do
          news.url = 'https://example.com'
          expect(news).to be_valid
        end

        it 'HTTPを許可する' do
          news.url = 'http://example.com'
          expect(news).to be_valid
        end
      end
    end

    describe 'published_at' do
      it '公開日時が空の場合は無効になる' do
        news.published_at = nil
        expect(news).not_to be_valid
        expect(news.errors[:published_at]).not_to be_empty
      end

      it '公開日時が正しく設定されている場合は有効になる' do
        news.published_at = Time.current
        expect(news).to be_valid
      end
    end
  end

  # トップページの「CoderDojo ニュース」は、同じ行き先が並び続けないよう、種類ごとに数を抑える
  describe '.mixed_recent（行き先の種類ごとに数を抑えた新着）' do
    def news_at(url, days_ago, channel: nil)
      create(:news, url: url, published_at: days_ago.days.ago, channel: channel)
    end

    it '動画は 1 つのチャンネルから 1 本まで、ほかは種類ごとに per 件までにし、新しい順に limit 件を返す' do
      dojocon = (1..3).map { |i| news_at("https://www.youtube.com/watch?v=d#{i}", i, channel: 'DojoCon Japan') }
      coolest = (1..2).map { |i| news_at("https://www.youtube.com/watch?v=c#{i}", 5 + i, channel: 'Coolest Projects Japan') }
      podcast = news_at('https://coderdojo.jp/podcasts/1', 10)
      press   = news_at('https://prtimes.jp/main/html/rd/p/1.html', 20)
      notices = (1..3).map { |i| news_at("https://news.coderdojo.jp/2026/1/#{i}/", 30 + i) }

      expect(News.mixed_recent(limit: 6, per: 2)).to eq [dojocon[0], coolest[0], podcast, press, notices[0], notices[1]]
    end

    it 'どの種類にも当たらない URL も 1 つの種類として数える' do
      others = (1..3).map { |i| news_at("https://example.com/#{i}", i) }
      expect(News.mixed_recent(limit: 6, per: 2)).to eq others.first(2)
    end

    it 'DojoLetter は含めない' do
      create(:news, title: 'DojoLetter Vol.1', url: 'https://news.coderdojo.jp/letter/', published_at: 1.day.ago)
      expect(News.mixed_recent(limit: 6, per: 2)).to be_empty
    end
  end

  describe 'スコープ' do
    describe '.recent' do
      it '公開日時の降順で並び替える' do
        old_news = create(:news, published_at: 2.days.ago)
        new_news = create(:news, published_at: 1.day.ago)

        expect(News.recent).to eq([new_news, old_news])
      end
    end
  end

  describe '#formatted_title' do
    it '先頭文字が絵文字ならそのまま返す' do
      news = build(:news, title: '🔔 新着', url: 'https://news.coderdojo.jp/123')
      expect(news.formatted_title).to eq '🔔 新着'
    end

    context '先頭文字が絵文字でない場合' do
      it 'タイトルに「寄贈」が含まれる場合は🎁を付与する' do
        news = build(:news, title: 'ノートPC 233台を寄贈しました', url: 'https://news.coderdojo.jp/2025/12/18/pc-donation')
        expect(news.formatted_title).to eq '🎁 ノートPC 233台を寄贈しました'
      end

      it 'ポッドキャストURLはタイトルの「寄贈」より優先される' do
        news = build(:news, title: 'ポッドキャストで寄贈について話しました', url: 'https://coderdojo.jp/podcasts/50')
        expect(news.formatted_title).to eq '📻 ポッドキャストで寄贈について話しました'
      end

      it 'ポッドキャストのURLには📻を付与する' do
        news = build(:news, title: 'エピソード33', url: 'https://coderdojo.jp/podcasts/33')
        expect(news.formatted_title).to eq '📻 エピソード33'
      end

      it 'PR TIMESのURLには📢を付与する' do
        news = build(:news, title: 'プレスリリース', url: 'https://prtimes.jp/main/html/rd/p/000000001.000038935.html')
        expect(news.formatted_title).to eq '📢 プレスリリース'
      end

      it 'YouTube の動画のURLには📺を付与する' do
        news = build(:news, title: 'Digest - Coolest Projects Japan 2026', url: 'https://www.youtube.com/watch?v=Jbm3Fe7GhzA')
        expect(news.formatted_title).to eq '📺 Digest - Coolest Projects Japan 2026'
      end

      it 'その他のURLには📰を付与する' do
        news = build(:news, title: '更新情報', url: 'https://news.coderdojo.jp/2025/12/06/dojoletter')
        expect(news.formatted_title).to eq '📰 更新情報'
      end
    end
  end

  describe '#link_url' do
    it 'ポッドキャストの絶対URLを相対パスに変換する' do
      news = build(:news, url: 'https://coderdojo.jp/podcasts/33')
      expect(news.link_url).to eq '/podcasts/33'
    end

    it 'その他のURLはそのまま返す' do
      news = build(:news, url: 'https://news.coderdojo.jp/2025/12/06/dojoletter')
      expect(news.link_url).to eq 'https://news.coderdojo.jp/2025/12/06/dojoletter'

      news2 = build(:news, url: 'https://prtimes.jp/main/html/rd/p/000000001.000038935.html')
      expect(news2.link_url).to eq 'https://prtimes.jp/main/html/rd/p/000000001.000038935.html'
    end
  end

  describe '#internal_link?' do
    context '内部リンクの場合' do
      it 'coderdojo.jpドメインのURLはtrueを返す' do
        news = build(:news, url: 'https://coderdojo.jp/podcasts/33')
        expect(news.internal_link?).to be true
      end

      it '相対パスで始まるURLはtrueを返す' do
        news = build(:news, url: '/kata')
        expect(news.internal_link?).to be true
      end
    end

    context '外部リンクの場合' do
      it 'news.coderdojo.jpサブドメインはfalseを返す' do
        news = build(:news, url: 'https://news.coderdojo.jp/2025/12/06/dojoletter')
        expect(news.internal_link?).to be false
      end

      it 'prtimes.jpドメインはfalseを返す' do
        news = build(:news, url: 'https://prtimes.jp/main/html/rd/p/000000001.000038935.html')
        expect(news.internal_link?).to be false
      end

      it '他の外部ドメインはfalseを返す' do
        news = build(:news, url: 'https://example.com/article')
        expect(news.internal_link?).to be false
      end
    end
  end

  describe '#to_type' do
    it 'coderdojo.jp/podcasts のURLは「ポッドキャスト」を返す' do
      news = build(:news, url: 'https://coderdojo.jp/podcasts/33')
      expect(news.to_type).to eq 'ポッドキャスト'
    end

    it 'prtimes.jp のURLは「プレスリリース」を返す' do
      news = build(:news, url: 'https://prtimes.jp/main/html/rd/p/000000001.000038935.html')
      expect(news.to_type).to eq 'プレスリリース'
    end

    it 'news.coderdojo.jp のURLは「お知らせ」を返す' do
      news = build(:news, url: 'https://news.coderdojo.jp/2025/12/06/dojoletter')
      expect(news.to_type).to eq 'お知らせ'
    end

    it 'YouTube の動画のURLは「動画」を返す' do
      news = build(:news, url: 'https://www.youtube.com/watch?v=Jbm3Fe7GhzA')
      expect(news.to_type).to eq '動画'
    end

    it 'その他のURLは「ニュース」を返す' do
      news = build(:news, url: 'https://example.com/article')
      expect(news.to_type).to eq 'ニュース'
    end
  end
end
