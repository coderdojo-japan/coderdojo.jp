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

  scenario 'DojoLetter は画像の代わりに号数を出す' do
    create(:news, title: 'DojoLetter Vol.102 2026年09月号', image_url: nil)

    visit news_index_path
    expect(page).to have_css('.card-grid-image-placeholder', text: 'DojoLetter Vol.102')
  end
end
