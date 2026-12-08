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

  # /news と同じカードで、新しい順に 8 件だけ並べる（2 列で 4 行。続きは「全ての記事を読む」から）。
  # 動画は 1 つのチャンネルから 1 本まで、ほかは同じ行き先を 2 件までにし、動画などの連番でトップが埋まらないようにする
  scenario "新しい 8 件を、動画はチャンネルごとに 1 本・ほかは行き先ごとに 2 件までにして /news と同じカードで並べる" do
    3.times { |i| create(:news, title: "連番の動画 #{i}", url: "https://www.youtube.com/watch?v=v#{i}", channel: 'DojoCon Japan', published_at: (i + 1).hours.ago) }
    create(:news, title: '別の動画', url: 'https://www.youtube.com/watch?v=c0', channel: 'Coolest Projects Japan', published_at: 5.hours.ago)
    6.times { |i| create(:news, title: "記事 #{i}", url: "https://news.coderdojo.jp/#{i}/", published_at: (i + 2).days.ago) }
    create(:news, title: '放送', url: 'https://coderdojo.jp/podcasts/1', published_at: 10.days.ago)
    3.times { |i| create(:news, title: "発表 #{i}", url: "https://prtimes.jp/main/html/rd/p/#{i}.html", published_at: (i + 20).days.ago) }
    create(:news, title: '古い放送', url: 'https://coderdojo.jp/podcasts/2', published_at: 40.days.ago)

    visit root_path

    within 'section#news .card-grid' do
      # 動画 2 本（チャンネルごとに 1 本）・お知らせ 2 件（let! の news_item と記事 0）・放送 2 件・発表 2 件。
      # 発表 2 は種類ごとの上限で外れ、9 件目の候補は無いので 8 件
      expect(page).to have_selector('.card-grid-item', count: 8)
      expect(page).to have_content('古い放送')
      expect(page).to have_content('発表 1')
      expect(page).not_to have_content('発表 2')
      expect(page).to have_content('連番の動画 0')
      expect(page).not_to have_content('連番の動画 1')
      expect(page).to have_content('別の動画')
      expect(page).to have_content(news_item.title)
      expect(page).to have_content('記事 0')
      expect(page).not_to have_content('記事 1')
      expect(page).to have_content('放送')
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
