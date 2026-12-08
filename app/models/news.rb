class News < ApplicationRecord
  # URL patterns
  URL_ROOT     = %r{\Ahttps://coderdojo\.jp}.freeze
  URL_PODCAST  = %r{coderdojo\.jp/podcasts/\d+}.freeze
  URL_PRTIMES  = %r{prtimes\.jp}.freeze
  URL_NEWS     = %r{news\.coderdojo\.jp}.freeze
  URL_YOUTUBE  = %r{\Ahttps://www\.youtube\.com/watch\?v=}.freeze
  ROOT_DOMAIN  = 'https://coderdojo.jp'.freeze

  # 一覧のカードの画像を手元から配る置き場（rails news:thumbnails で作る）。
  # 画像の取り込み元のサーバーに、ページを開くたびに読みに行かないようにする
  THUMBS_DIR   = 'public/news/thumbs'.freeze

  # 画像の URL ごとに決まる、手元の画像のパス（記事の id は付け直されることがあるので URL から作る）
  def self.thumbnail_path(image_url)
    "#{THUMBS_DIR}/#{Digest::SHA256.hexdigest(image_url)[0, 16]}.webp"
  end

  scope :recent, -> { order(published_at: :desc) }

  # 新しい順に limit 件を返す。動画は 1 つのチャンネルから 1 本まで、ほかは行き先の種類（to_type）ごとに per 件まで。
  # 同じ所から続けて載った時（YouTube の連番の動画など）に、トップページがそれだけで埋まらないようにする。
  # 束は種類とチャンネルの数だけなので、新しい 50 件から選べば limit 件そろう
  def self.mixed_recent(limit:, per:)
    recent.where.not('title LIKE ?', 'DojoLetter%').limit(50)
          .group_by { it.url.match?(URL_YOUTUBE) ? [:youtube, it.channel] : it.to_type }
          .flat_map { |key, items| items.first(key.is_a?(Array) ? 1 : per) }
          .sort_by { -it.published_at.to_i }.first(limit)
  end

  validates :title,        presence: true
  validates :url,          presence: true,
                           uniqueness: true,
                           format: { with: /\Ahttps?:\/\/.*\z/i }
  validates :published_at, presence: true

  def formatted_title
    has_custom_emoji = title[0]&.match?(/[\p{Emoji}&&[^0-9#*]]/)
    return title if has_custom_emoji

    # Add preset Emoji to its prefix if title does not have Emoji.
    emoji = if url.match?(URL_PODCAST)
              '📻'
            elsif url.match?(URL_PRTIMES)
              '📢'
            elsif url.match?(URL_YOUTUBE)
              '📺'
            elsif title.include?('寄贈')
              '🎁'
            else
              '📰'
            end
    "#{emoji} #{title}"
  end

  # 一覧のカードの画像。取り込みで得た画像が無く、ポッドキャストの回なら、その回の一覧用の画像を使う
  def card_image
    if image_url.present?
      thumb = News.thumbnail_path(image_url)
      return File.exist?(thumb) ? thumb.delete_prefix('public') : image_url
    end

    episode_id = url[%r{/podcasts/(\d+)\z}, 1]
    Podcast.new(id: episode_id.to_i).thumbnail if episode_id
  end

  # 画像の無いカードに出す文字（DojoLetter は号数、ほかは日付）
  def card_placeholder
    title[/\ADojoLetter Vol\.\d+/] || published_at&.strftime('%m/%d')
  end

  # 押すと何が開くかを、押す前に分かるように示すカードの札
  def card_label
    case url
    when URL_YOUTUBE; 'YouTube で見る'
    when URL_PRTIMES; 'PR TIMES で読む'
    when URL_PODCAST; 'DojoCast で聴く'
    when URL_NEWS;    'ニュースを読む'
    end
  end

  def link_url
    # Convert absolute podcast URLs to relative paths for local development
    if url.match?(URL_PODCAST) && url.match?(URL_ROOT)
      url.sub(ROOT_DOMAIN, '')
    else
      url
    end
  end

  def internal_link?
    # Check if the link is internal (coderdojo.jp domain)
    url.match?(URL_ROOT) || url.start_with?('/')
  end

  def to_type
    # Return the type of news based on URL domain
    case url
    when URL_PODCAST; 'ポッドキャスト'
    when URL_PRTIMES; 'プレスリリース'
    when URL_NEWS;    'お知らせ'
    when URL_YOUTUBE; '動画'
    else
      'ニュース'
    end
  end
end
