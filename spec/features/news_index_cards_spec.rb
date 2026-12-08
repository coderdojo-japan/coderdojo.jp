require 'rails_helper'

RSpec.feature 'ニュースの一覧のカード', type: :feature do
  scenario '画像つきの記事は画像と題名のカードで並び、外部の記事は別タブで開く' do
    news = create(:news, title: '450 台のボードを寄贈', url: 'https://news.coderdojo.jp/2026/1/1/a/', image_url: 'https://news.coderdojo.jp/a.png')

    visit news_index_path
    card = find(".card-grid a.card-grid-item[href='#{news.url}']")
    expect(card[:target]).to eq '_blank'
    expect(card).to have_css("img[src='https://news.coderdojo.jp/a.png'][loading='lazy']")
    expect(card).to have_css('.card-grid-title', text: '🎁 450 台のボードを寄贈')
  end

  scenario 'カードの札で、押すと何が開くかを示す（別タブで開くものには外部リンクの印を付ける）' do
    video   = create(:news, title: 'Digest - Coolest Projects Japan 2026', url: 'https://www.youtube.com/watch?v=Jbm3Fe7GhzA')
    podcast = create(:news, title: '036 - DojoCon Japan 2026 ふりかえり', url: 'https://coderdojo.jp/podcasts/36')

    visit news_index_path
    card = find(".card-grid a.card-grid-item[href='#{video.link_url}']")
    expect(card[:target]).to eq '_blank'
    expect(card).to have_css('.card-grid-image .card-grid-label', text: 'YouTube で見る')
    expect(card).to have_css('.card-grid-label .fa-external-link')

    card = find(".card-grid a.card-grid-item[href='#{podcast.link_url}']")
    expect(card).to have_css('.card-grid-label', text: 'DojoCast で聴く')
    expect(card).not_to have_css('.card-grid-label .fa-external-link')
  end

  scenario 'DojoLetter は画像の代わりに号数を出す' do
    create(:news, title: 'DojoLetter Vol.102 2026年09月号', image_url: nil)

    visit news_index_path
    expect(page).to have_css('.card-grid-image-placeholder', text: 'DojoLetter Vol.102')
  end
end
