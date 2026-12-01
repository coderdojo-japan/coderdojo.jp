require 'rss'

namespace :podcasts do
  desc 'Anchor.fm から Podcast データ情報を取得して登録'
  task upsert: :environment do
    user_id = '626746926'
    console     = ActiveSupport::Logger.new(STDOUT)
    logger_file = ActiveSupport::Logger.new('log/podcasts.log')
    logger      = ActiveSupport::BroadcastLogger.new(logger_file, console)

    logger.info('==== START podcasts:upsert ====')

    PODCAST_RSS = (Rails.env.test? || Rails.env.staging?) ?
      Rails.root.join('spec', 'sample_anchorfm.rss').to_s :
      'https://anchor.fm/s/54d501e8/podcast/rss'
    rss = RSS::Parser.parse(PODCAST_RSS, false)

    if rss.items.length.zero?
      logger.info('No track exists. Maybe failed to set RSS URL?')
      exit
    end

    Podcast.transaction do
      rss.items.each_with_index do |item, index|
        episode_id = item.title.split('-').first.to_i
        raise StandardError.new("ID 取得に失敗しました。(Title: #{item.title})") if episode_id.zero?

        episode = Podcast.find_by(id: episode_id) || Podcast.new(id: episode_id)
        episode.new_record? ?
          logger.info("Creating: #{item.title   }") :
          logger.info("Updating: #{episode.title}")

        params = {
          title:          item.title,
          description:    item.description,
          content_size:   item.enclosure.length,
          duration:       item.itunes_duration.content,
          permalink:      item.link.split('/').last,
          permalink_url:  item.link,
          enclosure_url:  item.enclosure.url,
          published_date: item.pubDate.to_date,
        }
        params[:id] = episode_id if episode.new_record?

        episode.update!(params)
      end
    end

    logger.info('==== END podcasts:upsert ====')
    true
  end

  desc '一覧のカード用に、各回の表紙から幅 640px の webp（public/podcasts/thumbs/<id>.webp）を作る（要 ImageMagick）'
  task thumbnails: :environment do
    dir = Rails.root.join(Podcast::DIR_PATH, 'thumbs')
    FileUtils.mkdir_p(dir)
    Dir.glob("#{Podcast::DIR_PATH}/*.md").map { File.basename(it, '.md').to_i }.sort.each do |id|
      cover = Podcast.new(id: id).cover or next
      out   = dir.join("#{id}.webp")
      next if out.exist? && out.mtime >= File.mtime("public#{cover}")

      system('magick', "public#{cover}", '-resize', '640x', '-strip', '-quality', '80', out.to_s, exception: true)
      puts "#{cover} -> #{out.relative_path_from(Rails.root)}"
    end
  end
end
