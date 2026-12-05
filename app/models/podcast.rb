class Podcast < ApplicationRecord
  self.table_name = 'podcasts'
  DIR_PATH        = 'public/podcasts'
  WDAY2JAPANESE        = %w(日 月 火 水 木 金 土)
  YOUTUBE_PLAYLIST_ID  = 'PL94GDfaSQTmJxxnapafkApHYgQUJ6ABUU'
  APPLE_PODCASTS_URL   = 'https://podcasts.apple.com/jp/podcast/dojocast/id1458122473'
  SPOTIFY_URL          = 'https://open.spotify.com/show/2a31AnhS6bSO9eQBywc0KI'
  # Match timestamps at the beginning of lines (YouTube format)
  REGEX_TIMESTAMP  = /^((\d{1,2}:)?\d{1,2}:\d{2})/
  REGEX_YOUTUBE_ID = /watch\?v=([\w-]+)/

  validates :title,          presence: true
  validates :content_size,   presence: true
  validates :duration,       presence: true
  validates :permalink,      presence: true
  validates :permalink_url,  presence: true
  validates :enclosure_url,  presence: true
  validates :published_date, presence: true

  # instance methods
  # 題名の頭の番号（「036 - 」）を外したもの。番号の形だけを外し、題名の中の「-」（Wi-Fi など）は残す
  def title_without_number
    title.sub(/\A\d+\s*-\s*/, '')
  end

  def path
    "#{DIR_PATH}/#{id}.md"
  end

  def exist?(offset: 0)
    return false if self.path.include?("\u0000")
    return false if (self.id + offset).zero?
    File.exist?("#{DIR_PATH}/#{id + offset}.md")
  end

  def cover
    cover = Dir.glob("public/podcasts/#{self.id}.{jpg,png}")
    cover.blank? ? nil : cover.first[6..]
  end

  # 一覧のカード用の画像。小さい webp（rails podcasts:thumbnails で作る）が無ければ表紙を使う
  def thumbnail
    thumb = "#{DIR_PATH}/thumbs/#{id}.webp"
    File.exist?(thumb) ? thumb.delete_prefix('public') : cover
  end

  def content
    exist? ? File.read(path) : ''
  end

  def youtube_id
    content.match(REGEX_YOUTUBE_ID)[1]
  end
end
