class HomeController < ApplicationController
  def show
    @dojo_count = Dojo.active_dojos_count
    @regions_and_dojos = Dojo.group_by_region_on_active
    @prefectures_and_dojos = Dojo.group_by_prefecture_on_active
    @news_items = News.recent.where.not('title LIKE ?', 'DojoLetter%').limit(6)
  end
end
