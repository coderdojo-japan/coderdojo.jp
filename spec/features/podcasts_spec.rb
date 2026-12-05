require 'rails_helper'

RSpec.feature 'Podcasts', type: :feature do
  describe 'GET documents' do
    scenario 'Podcast index should be exist' do
      @podcast = create(:podcast)
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) { "title\nhttps://www.youtube.com/watch?v=test123\n" }
      allow(Podcast).to  receive(:order).and_return([@podcast].reverse)

      visit '/podcasts'
      expect(page).to have_http_status(:success)
    end

    scenario 'これまでの収録は、画像と題名のカードで並ぶ（yasslab.jp のお知らせと同じ形）' do
      @podcast = create(:podcast, title: '036 - DojoCon Japan 2026 ふりかえり')
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) { "title\nhttps://www.youtube.com/watch?v=test123\n" }
      allow(@podcast).to receive(:thumbnail) { "/podcasts/thumbs/#{@podcast.id}.webp" }
      allow(Podcast).to  receive(:order).and_return([@podcast].reverse)

      visit '/podcasts'
      card = find("#episodes + .card-grid a.card-grid-item[href='#{podcast_path(@podcast)}']")
      expect(card).to have_css("img[src='/podcasts/thumbs/#{@podcast.id}.webp'][loading='lazy'][alt='036 - DojoCon Japan 2026 ふりかえり']")
      expect(card).to have_css('.card-grid-title', text: '036 - DojoCon Japan 2026 ふりかえり')
    end

    scenario '画像の無い回は、日付のプレースホルダーのカードになる' do
      @podcast = create(:podcast, title: '000 - 画像なし', published_date: Date.new(2026, 12, 1))
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) { "title\nhttps://www.youtube.com/watch?v=test123\n" }
      allow(@podcast).to receive(:thumbnail) { nil }
      allow(Podcast).to  receive(:order).and_return([@podcast].reverse)

      visit '/podcasts'
      card = find("a.card-grid-item[href='#{podcast_path(@podcast)}']")
      expect(card).to have_css('.card-grid-image-placeholder', text: '12/01')
      expect(card).to have_css('.card-grid-title', text: '000 - 画像なし')
    end

    scenario 'アプリで聴くボタンは Apple Podcasts と Spotify を同じ形で並べる' do
      @podcast = create(:podcast)
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) { "title\nhttps://www.youtube.com/watch?v=test123\n" }
      allow(Podcast).to  receive(:order).and_return([@podcast].reverse)

      visit '/podcasts'
      expect(page).to have_css '#app h2#subscribe', text: 'アプリで聴く'
      within '#app .btn-cover' do
        expect(page).to have_link 'Apple Podcasts で聴く', href: Podcast::APPLE_PODCASTS_URL, class: 'btn-blue'
        expect(page).to have_link 'Spotify で聴く',        href: Podcast::SPOTIFY_URL,        class: 'btn-blue'
      end
    end

    scenario 'Charter should be exist' do
      @podcast = create(:podcast)
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:exist?).with(offset: -1) { false }
      allow(@podcast).to receive(:content) { "title\n収録日: 2019/05/10\nhttps://www.youtube.com/watch?v=test123\n..." }
      allow(Podcast).to  receive(:find_by).with(id: @podcast.id.to_s) { @podcast }
      allow(Podcast).to  receive(:order).and_return([@podcast].reverse)

      visit "/podcasts/#{@podcast.id}"
      expect(page).to have_http_status(:success)

      target = 'Top'
      expect(page).to have_link target, href: podcasts_path
      click_link target, match: :first
      expect(page).to have_http_status(:success)
    end

    # 前後の回へのナビに、行き先の回の題名を切り詰めて出す（「« prev」だけでは行き先が分からない）
    scenario '前後の回の題名がナビに出る（DB に無い回は prev / next だけ）' do
      prev_one = create(:podcast, title: '001 - とても長い前の回の題名で、ナビの帯に入りきらないので切り詰めて出す回', enclosure_url: 'https://ccc.ddd/1.mp3')
      @podcast = create(:podcast, title: '002 - この回', enclosure_url: 'https://ccc.ddd/2.mp3')
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) { "title\n収録日: 2019/05/10\nhttps://www.youtube.com/watch?v=test123\n..." }
      allow(Podcast).to  receive(:find_by).with(id: @podcast.id.to_s) { @podcast }

      visit "/podcasts/#{@podcast.id}"
      expect(page).to have_http_status(:success)
      prev_link = find_link(href: "/podcasts/#{prev_one.id}", match: :first)
      expect(prev_link.text).to include 'prev'
      expect(prev_link.text).to include 'とても長い前の回の題名'
      expect(prev_link.text).not_to include '001 -'
      expect(prev_link.text).not_to include '切り詰めて出す回' # 長い題名は切り詰める
      expect(prev_link[:title]).to eq 'とても長い前の回の題名で、ナビの帯に入りきらないので切り詰めて出す回' # 全文はホバーで
      next_link = find_link(href: "/podcasts/#{@podcast.id + 1}", match: :first)
      expect(next_link.text.strip).to eq 'next »' # 次の回は DB に無いので題名は出さない
    end

    scenario 'Load doc file with absolute path' do
      @podcast = create(:podcast)
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) { "title\n収録日: 2019/05/10\nhttps://www.youtube.com/watch?v=test123\n..." }
      allow(Podcast).to  receive(:find_by).with(id: @podcast.id.to_s) { @podcast }
      allow(Podcast).to  receive(:order).and_return([@podcast].reverse)

      visit  "/podcasts/#{@podcast.id}"
      target = 'DojoCast'
      expect(page).to have_http_status(:success)
      expect(page).to have_link target, href: '/podcasts'
      click_link target, match: :first
      expect(page).to have_http_status(:success)
    end

    scenario 'Show note timestamps are converted to YouTube links' do
      @podcast = create(:podcast)
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) {
        <<~CONTENT
          タイトル
          収録日: 2019/05/10

          YouTubeリンク: https://www.youtube.com/watch?v=Dd9IYiF0R6E

          ## Shownote

          00:00:00 米国系 IT 企業から CoderDojo へ、233台のノートPC寄贈
          00:25:01 AI と遊んでみる回の動画 https://youtu.be/BYpa1CcYtss?t=1425
          00:59:14 CASE Shinjuku 利用者と CoderDojo の繋がり
          01:00:57 CASE Shinjuku の英語アクセスページ https://case-shinjuku.com/english
        CONTENT
      }
      allow(Podcast).to  receive(:find_by).with(id: @podcast.id.to_s) { @podcast }

      visit  "/podcasts/#{@podcast.id}"
      expect(page).to have_http_status(:success)

      # タイムスタンプがYouTubeリンクに変換されているか確認
      expect(page).to have_link '00:00:00', href: 'https://youtu.be/Dd9IYiF0R6E?t=00h00m00s'
      expect(page).to have_link '00:25:01', href: 'https://youtu.be/Dd9IYiF0R6E?t=00h25m01s'
      expect(page).to have_link '00:59:14', href: 'https://youtu.be/Dd9IYiF0R6E?t=00h59m14s'
      expect(page).to have_link '01:00:57', href: 'https://youtu.be/Dd9IYiF0R6E?t=01h00m57s'

      # 既存のURL付きタイムスタンプはそのまま表示されること
      expect(page).to have_content 'AI と遊んでみる回の動画 https://youtu.be/BYpa1CcYtss?t=1425'
      expect(page).to have_content 'CASE Shinjuku の英語アクセスページ https://case-shinjuku.com/english'
    end

    scenario 'Show note timestamps with mm:ss format are converted to YouTube links' do
      @podcast = create(:podcast)
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) {
        <<~CONTENT
          タイトル
          収録日: 2019/05/10

          YouTubeリンク: https://www.youtube.com/watch?v=test123

          ## Shownote

          00:30 オープニング
          05:45 メインテーマ
          59:59 エンディング
        CONTENT
      }
      allow(Podcast).to  receive(:find_by).with(id: @podcast.id.to_s) { @podcast }

      visit  "/podcasts/#{@podcast.id}"
      expect(page).to have_http_status(:success)

      # mm:ss形式のタイムスタンプもYouTubeリンクに変換されているか確認
      expect(page).to have_link '00:30', href: 'https://youtu.be/test123?t=00m30s'
      expect(page).to have_link '05:45', href: 'https://youtu.be/test123?t=05m45s'
      expect(page).to have_link '59:59', href: 'https://youtu.be/test123?t=59m59s'
    end

    scenario 'Show note timestamps with m:ss format (single digit minutes) are converted to YouTube links' do
      @podcast = create(:podcast)
      allow(@podcast).to receive(:exist?) { true }
      allow(@podcast).to receive(:content) {
        <<~CONTENT
          タイトル
          収録日: 2019/05/10

          YouTubeリンク: https://www.youtube.com/watch?v=episode21

          ## Shownote

          0:00 ゲスト自己紹介
          0:54 TFabWorks 無償レンタルプログラム
          2:10 2019年の年末から動き出した
          9:25 レンタルの種類
        CONTENT
      }
      allow(Podcast).to  receive(:find_by).with(id: @podcast.id.to_s) { @podcast }

      visit  "/podcasts/#{@podcast.id}"
      expect(page).to have_http_status(:success)

      # m:ss形式（一桁の分）のタイムスタンプもYouTubeリンクに変換されているか確認
      expect(page).to have_link '0:00', href: 'https://youtu.be/episode21?t=0m00s'
      expect(page).to have_link '0:54', href: 'https://youtu.be/episode21?t=0m54s'
      expect(page).to have_link '2:10', href: 'https://youtu.be/episode21?t=2m10s'
      expect(page).to have_link '9:25', href: 'https://youtu.be/episode21?t=9m25s'
    end
  end
end
