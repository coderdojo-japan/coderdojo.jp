require 'rss'
require 'net/http'
require 'json'
require 'cgi'

TEST_NEWS_FEED = Rails.root.join('spec', 'fixtures', 'sample_news.rss').freeze
DOJO_NEWS_FEED = 'https://news.coderdojo.jp/feed/'.freeze
DOJO_NEWS_JSON = 'https://news.coderdojo.jp/wp-json/wp/v2/posts'.freeze
PR_TIMES_FEED  = 'https://prtimes.jp/companyrdf.php?company_id=38935'.freeze
DOJO_CAST_FEED = 'https://coderdojo.jp/podcasts.rss'.freeze

# 公式カンファレンスの YouTube チャンネル（CoderDojo Japan のチャンネルは DojoCast として載せているので含めない）
YOUTUBE_FEEDS  = {
  'DojoCon Japan'          => 'https://www.youtube.com/feeds/videos.xml?channel_id=UCX3tz875ZDtU85rFkYuwl5w',
  'Coolest Projects Japan' => 'https://www.youtube.com/feeds/videos.xml?channel_id=UCQLuJ1IPTdgEfaf-41DVaEQ',
}.freeze

NEWS_YAML_PATH = 'db/news.yml'.freeze
NEWS_LOGS_PATH = 'log/news.log'.freeze
TASK_LOGGER    = ActiveSupport::BroadcastLogger.new(
                   ActiveSupport::Logger.new(NEWS_LOGS_PATH),
                   ActiveSupport::Logger.new(STDOUT)
                 )

# DojoNews (WordPress) REST API から全投稿を取得するメソッド
# https://news.coderdojo.jp/wp-json/wp/v2/posts (JSON)
def fetch_dojo_news_posts(api_endpoint)
  items = []

  loop.with_index(1) do |_, page|
    uri = URI(api_endpoint)
    uri.query = URI.encode_www_form(page: page, per_page: 100, status: 'publish', _embed: 'wp:featuredmedia')

    response = Net::HTTP.get_response(uri)
    # 失敗を空として扱うと、YAML の上書きとデプロイ時の news:upsert で DB から記事が消えるので止める
    raise "WordPress API から取得できません（ページ #{page}）: #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    posts = JSON.parse(response.body)

    posts.each do |post|
      items << {
        'url'          => post['link'],
        'title'        => post['title']['rendered'],
        'published_at' => Time.parse(post['date_gmt'] + ' UTC').in_time_zone('Asia/Tokyo').iso8601,
        'image_url'    => featured_image_url(post)
      }
    end

    TASK_LOGGER.info("📄 WordPress API: ページ #{page} から #{posts.size} 件取得")

    # 最後のページの次は 400 が返るので、総ページ数で止める
    break if page >= Integer(response['X-WP-TotalPages'])
  end

  # 0 件だと合計の 1 割の下限をくぐることがあるので、取得元ごとに止める
  raise 'WordPress API から取得した記事が 0 件です' if items.empty?

  items
end

# 一覧のカードに出すアイキャッチ画像（中くらいの大きさ。無ければ原寸。アイキャッチが無い記事は nil）
def featured_image_url(post)
  media = post.dig('_embedded', 'wp:featuredmedia', 0) or return nil
  media.dig('media_details', 'sizes', 'medium_large', 'source_url') || media['source_url']
end

# 記事のページの og:image を返す。取れない時は記事の取り込みを止めず nil を返す（画像が無くてもカードは出せる）
def fetch_og_image(url)
  response = Net::HTTP.get_response(URI(url))
  unless response.is_a?(Net::HTTPSuccess)
    TASK_LOGGER.warn("⚠️ og:image を取れません（#{response.code}）: #{url}")
    return nil
  end

  content = response.body[/<meta property="og:image" content="([^"]+)"/, 1]
  content && CGI.unescapeHTML(content)
rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, SystemCallError => e
  TASK_LOGGER.warn("⚠️ og:image を取れません（#{e.class}）: #{url}")
  nil
end

# 前回の news.yml に画像がある記事は、取り直さずに引き継ぐ（取れない日に画像が消えず、毎回の取得も新しい記事だけで済む）
def og_image_for(url, known_images)
  known_images[url] || fetch_og_image(url)
end

# PR TIMES RSS フィードからすべてのプレスリリースを取得するメソッド
def fetch_prtimes_posts(rss_feed_url, known_images = {})
  feed = RSS::Parser.parse(rss_feed_url, false)
  raise 'PR TIMES から取得した記事が 0 件です' if feed.items.empty?

  feed.items.map do |item|
    published_at = if item.respond_to?(:dc_date) && item.dc_date
                     item.dc_date.in_time_zone('Asia/Tokyo').iso8601
                   else
                     raise "PR TIMES feed: dc:date not found for item: #{item.link}"
                   end

    {
      'url'          => item.link,
      'title'        => item.title,
      'published_at' => published_at,
      'image_url'    => og_image_for(item.link, known_images)
    }
  end
end

# DojoCast ポッドキャスト RSS フィードから取得するメソッド
def fetch_podcast_posts(rss_feed_url)
  feed = RSS::Parser.parse(rss_feed_url, false)
  raise 'DojoCast から取得したエピソードが 0 件です' if feed.items.empty?

  feed.items.map do |item|
    # タイトルの先頭3桁の数字から内部リンクを生成
    # 例: "033 - タイトル" → /podcasts/33
    # 例: "001 - タイトル" → /podcasts/1
    unless item.title =~ /^(\d{3})\s/
      raise "DojoCast episode number not found in title: #{item.title}"
    end

    episode_number = $1.to_i  # 033 → 33, 001 → 1
    internal_url = "https://coderdojo.jp/podcasts/#{episode_number}"

    {
      'url'          => internal_url,
      'title'        => item.title,
      'published_at' => item.pubDate.in_time_zone('Asia/Tokyo').iso8601
    }
  end
end

# YouTube チャンネルの RSS（Atom）から動画を取得するメソッド
def fetch_youtube_posts(feed_url, channel_name)
  feed = RSS::Parser.parse(feed_url, false)
  raise "YouTube（#{channel_name}）から取得した動画が 0 件です" if feed.items.empty?

  feed.items.map do |entry|
    # 動画の ID は entry の id（yt:video:ID）から読む。link は Shorts だと /shorts/ID になるので使わず、
    # URL は ID から watch?v= の形で作り直す（News::URL_YOUTUBE に当てはまるようにそろえる）
    video_id = entry.id.content[/\Ayt:video:([\w-]+)\z/, 1] or raise "YouTube（#{channel_name}）の動画の ID が読めません: #{entry.id.content}"
    url      = "https://www.youtube.com/watch?v=#{video_id}"

    {
      'url'          => url,
      'title'        => entry.title.content,
      'published_at' => entry.published.content.in_time_zone('Asia/Tokyo').iso8601,
      'image_url'    => "https://i.ytimg.com/vi/#{video_id}/hqdefault.jpg",
      'channel'      => channel_name
    }
  end
end

# YouTube の RSS は新しい 15 本までしか返さないので、前回の news.yml にあって今回の RSS に無い動画は引き継ぐ
# （引き継がないと古い動画が日ごとに消え、1 割の下限でも止まる）。消したい動画は db/news.yml から手で消す
def carry_over_youtube_posts(previous_items, fetched_items)
  fetched_urls = fetched_items.map { it['url'] }
  previous_items.filter_map do |item|
    item.except('id') if item['url'].match?(News::URL_YOUTUBE) && !fetched_urls.include?(item['url'])
  end
end

# news.yml に書き出す 1 件（キーの順を固定し、無いキーは書かない）。
# キーを足したら、ここにも足す（足し忘れると毎日の news:fetch でそのキーが消える）
def news_yaml_entry(item)
  item.slice('id', 'url', 'title', 'published_at', 'image_url', 'channel').compact
end

namespace :news do
  desc "ニュースフィードを取得し、#{NEWS_YAML_PATH} を作り直す（YouTube の動画は前回の分を引き継ぐ）"
  task fetch: :environment do
    # ロガー設定（ファイル＋コンソール出力）
    TASK_LOGGER.info('==== START news:fetch ====')

    # 1. 前回の件数を覚えておく（取得に失敗した時に、空の news.yml を残さないよう先に消さない）
    previous_items = File.exist?(NEWS_YAML_PATH) ? Array(YAML.load_file(NEWS_YAML_PATH)) : []
    previous_count = previous_items.size
    known_images   = previous_items.to_h { [it['url'], it['image_url']] }.compact

    # 2. 環境に応じたデータソースから取得
    if Rails.env.test? || Rails.env.staging?
      # テスト環境: サンプルRSS（RSS 2.0、pubDateのみ）
      TASK_LOGGER.info("🧪 テスト環境: サンプルRSSから取得")
      items = RSS::Parser.parse(TEST_NEWS_FEED, false).items.map { |item|
        {
          'url'          => item.link,
          'title'        => item.title,
          'published_at' => item.pubDate.in_time_zone('Asia/Tokyo').iso8601
        }
      }
    else
      # 本番環境: WordPress REST API + PR TIMES RSS + Podcast RSS + YouTube RSS
      dojo_news_items = fetch_dojo_news_posts(DOJO_NEWS_JSON)
      TASK_LOGGER.info("📰 news.coderdojo.jp から #{dojo_news_items.size} 件を取得")

      prtimes_items = fetch_prtimes_posts(PR_TIMES_FEED, known_images)
      TASK_LOGGER.info("📢 PR TIMES から #{prtimes_items.size} 件を取得")

      podcast_items = fetch_podcast_posts(DOJO_CAST_FEED)
      TASK_LOGGER.info("📻 DojoCast から #{podcast_items.size} 件を取得")

      youtube_items = YOUTUBE_FEEDS.flat_map do |channel_name, feed_url|
        fetch_youtube_posts(feed_url, channel_name).tap { TASK_LOGGER.info("📺 YouTube（#{channel_name}）から #{it.size} 件を取得") }
      end
      youtube_items += carry_over_youtube_posts(previous_items, youtube_items)

      items = dojo_news_items + prtimes_items + podcast_items + youtube_items
    end

    # 取得元が記事の一部しか返さないと、news.yml が縮み、デプロイ時の news:upsert が DB から記事を消す。
    # 記事の削除で 1〜2 件減ることはあるが、1 割以上減るのは取得の失敗とみなして止める。
    # 本当に大量に消す時は、db/news.yml を手で編集してコミットする
    if items.size < previous_count * 0.9
      raise "取得した記事が前回より大きく減りました（#{previous_count} 件 → #{items.size} 件）。取得元を確かめてください"
    end

    # 3. 古い順にソートして ID を付与（ISO 8601 なら文字列のままソート可能）
    items_by_oldest = items.sort_by    { |item| item['published_at'] }
    items_by_oldest.each.with_index(1) { |item, index| item['id'] = index }

    # 4. 最新順にソートして YAML ファイルに書き出す（キーの順は news_yaml_entry）
    File.open(NEWS_YAML_PATH, 'w') do |file|
      file.write(items_by_oldest.reverse.map { news_yaml_entry(it) }.to_yaml(line_width: -1))
    end

    TASK_LOGGER.info("✅ 合計 #{items_by_oldest.size} 件を news.yml に保存しました")
    TASK_LOGGER.info("📌 次は 'bundle exec rails news:upsert' でデータベースに反映してください")
    TASK_LOGGER.info("====  END news:fetch  ====")
    TASK_LOGGER.info("")
  end


  desc "#{NEWS_YAML_PATH} からデータベースに upsert (YAMLのIDを使用)"
  task upsert: :environment do
    TASK_LOGGER.info "==== START news:upsert ===="

    news_items = YAML.safe_load File.read(NEWS_YAML_PATH)
    created_count = 0
    updated_count = 0

    News.transaction do
      # まず、同じURLだが異なるIDのレコードを削除
      news_items.each do |item|
        existing_with_different_id = News.where(url: item['url']).where.not(id: item['id']).first
        if existing_with_different_id
          TASK_LOGGER.info "[News] Removing duplicate: ID:#{existing_with_different_id.id} (URL: #{item['url']}) to be replaced by ID:#{item['id']}"
          existing_with_different_id.destroy
        end
      end

      news_items.each do |item|
        # YAMLのIDを使ってレコードを検索または初期化
        news = News.find_or_initialize_by(id: item['id'])
        news.assign_attributes(
          url:          item['url'],
          title:        item['title'],
          published_at: item['published_at'],
          image_url:    item['image_url'],
          channel:      item['channel']
        )

        is_new_record = news.new_record?
        if is_new_record || news.changed?
          news.save!

          status = is_new_record ? 'new' : 'updated'
          created_count += 1 if     is_new_record
          updated_count += 1 unless is_new_record

          TASK_LOGGER.info "[News] ID #{format('%04d', news.id)}: #{news.published_at.to_date} #{news.title} (#{status})"
        end
      end

      # YAMLに存在しないレコードを削除
      yaml_ids = news_items.map { |item| item['id'] }
      deleted_count = News.where.not(id: yaml_ids).destroy_all.size
      if deleted_count > 0
        TASK_LOGGER.info "Deleted #{deleted_count} items that are not in YAML."
      end
    end

    TASK_LOGGER.info "Upserted #{created_count + updated_count} items (#{created_count} new, #{updated_count} updated)."
    TASK_LOGGER.info "==== END news:upsert ===="
    TASK_LOGGER.info ""
  end

  desc "一覧のカード用に、#{NEWS_YAML_PATH} の画像を落として幅 640px の webp（public/news/thumbs/）を作る（要 ImageMagick。作った後に tinify で縮めてコミットする）"
  task thumbnails: :environment do
    FileUtils.mkdir_p(News::THUMBS_DIR)
    image_urls = YAML.safe_load_file(NEWS_YAML_PATH).filter_map { it['image_url'] }.uniq

    image_urls.each do |image_url|
      out = News.thumbnail_path(image_url)
      next if File.exist?(out)

      response = Net::HTTP.get_response(URI(image_url))
      unless response.is_a?(Net::HTTPSuccess)
        TASK_LOGGER.warn("⚠️ 画像を取れません（#{response.code}）: #{image_url}")
        next
      end

      Tempfile.create('news-image', binmode: true) do |file|
        file.write(response.body)
        file.close
        system('magick', file.path, '-resize', '640x>', '-strip', '-quality', '80', out, exception: true)
      end
      TASK_LOGGER.info("🖼️ #{image_url} -> #{out}")
    end
  end
end
