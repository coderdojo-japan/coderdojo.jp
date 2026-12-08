# -*- coding: utf-8 -*-
require 'rails_helper'

RSpec.feature "NewsSection", type: :feature do
  let!(:news_item) { create(:news) }

  scenario "ニュースセクションにニュース項目が表示される" do
    visit root_path(anchor: 'news')

    within 'section#news' do
      expect(page).to have_link(href: news_item.url)
      expect(page).to have_content(news_item.title)
      expect(page).not_to have_selector("a[target='_blank']")
      expect(page).to have_link('全ての記事を読む', href: news_index_path)
    end
  end

  # /news と同じカードで、新しい順に 6 件だけ並べる（続きは「全ての記事を読む」から）
  scenario "新しい 6 件を、/news と同じカードで並べる" do
    6.times { |i| create(:news, title: "記事 #{i}", published_at: (i + 2).days.ago) }

    visit root_path

    within 'section#news .card-grid' do
      expect(page).to have_selector('.card-grid-item', count: 6)
      expect(page).to have_content(news_item.title)
      expect(page).to have_content('記事 4')
      expect(page).not_to have_content('記事 5')
    end
  end

  # 定期の号は /news にだけ並べる（トップには、購読の案内が別にある）
  scenario "定期の号はトップに並べず、/news に並べる" do
    create(:news, title: 'DojoLetter Vol.999 2099年01月号', published_at: Time.current)

    visit root_path
    within('section#news .card-grid') { expect(page).not_to have_content('Vol.999') }

    visit news_index_path
    expect(page).to have_content('Vol.999')
  end
end
