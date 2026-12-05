class PodcastsController < ApplicationController
  def index
    @title         = 'DojoCast'
    @description   = 'CoderDojo に関わる人々をハイライトする Podcast 📻✨'
    @episodes      = Podcast.order(:published_date).reverse
    @url           = request.url

    # GET /podcasts.rss
    @art_work_url  = "https://coderdojo.jp/podcasts/cover.jpg"
    @author        = "一般社団法人 CoderDojo Japan"
    @copyright     = "Copyright © 2012-#{Time.current.year} #{@author}"
    @anchorfm_user = 'coderdojo-japan'

    respond_to do |format|
      format.html
      format.rss  { render 'feed', layout: false }
      # GET /podcasts.json: 一覧だけ（各回の /podcasts/:id.json は 406 のまま。spec/requests/unknown_format_spec.rb）
      # 出す項目は明示して固定する。公開した JSON は、ほかから使われると項目を消せなくなる
      format.json do
        render json: @episodes.map { |e|
          e.as_json(only: %i[id title description published_date duration])
           .merge('url' => helpers.sanitize_url(podcast_url(e)), 'audio_url' => e.enclosure_url) # Host が壊れていても 500 にしない（spec/requests/broken_host_spec.rb）
        }
      end
    end
  end

  def show
    @episode = Podcast.find_by(id: params[:id])
    if @episode.nil?
      flash[:warning] = '該当する番組が見つかりませんでした 💦'
      return redirect_to podcasts_path
    end

    @url     = request.url
    @title   = @episode.title.split('-').last.strip
    @date    = @episode.published_date.strftime("%Y年%-m月%-d日（#{Podcast::WDAY2JAPANESE[@episode.published_date.wday]}）")
    @youtube_id = @episode.youtube_id
    # ナビに前後の回の題名を出すため、前後の回を 1 回でまとめて引く（DB に無い回は nil で、題名を出さない）
    @neighbors = Podcast.where(id: [@episode.id - 1, @episode.id + 1]).index_by(&:id)
    @content = Kramdown::Document.new(
                                  self.convert_shownote(@episode.content),
                                  input: 'GFM').to_html
  end

  private

  def convert_shownote(content)
    shownote = <<~HTML
      <h2 id='shownote'>
        <a href='#shownote'>🎤</a>
        Shownote
        <small>(話したこと)</small>
      </h2>
    HTML
    content.gsub!(/(#+) Shownote/) { shownote }

    return content unless content.match?(Podcast::REGEX_YOUTUBE_ID)
    youtube_id = content.match(Podcast::REGEX_YOUTUBE_ID)[1]
    # formats を明示する。省略するとリクエストの形式を引き継ぐため、/podcasts/14.jpg
    # のようなアクセスで _youtube_embed.jpeg.* を探しに行き ActionView::MissingTemplate
    # (500) になる。この埋め込みは常に HTML なので形式は固定でよい。
    # 形式が合わないだけのリクエストは、この後の暗黙の render が
    # ActionController::UnknownFormat を投げ、Rails がそれを 406 にマップする。
    # cf. https://github.com/coderdojo-japan/coderdojo.jp/pull/1891
    embed = render_to_string(partial: 'podcasts/youtube_embed',
                             formats: [:html],
                             locals:  { youtube_id: youtube_id })
    content.gsub!(/<a[^>]+>\s*<img[^>]+Cover Photo[^>]*>\s*<\/a>/m, embed)
    return content unless content.match?(Podcast::REGEX_TIMESTAMP)
    content.gsub!(Podcast::REGEX_TIMESTAMP) do
        original_t = $1
        parts = original_t.split(':')

        # タイムスタンプをh:m:s形式に変換
        if parts.size == 3
          # 00:00:00 形式
          h, m, s = parts
          t = "#{h}h#{m}m#{s}s"
        elsif parts.size == 2
          # 00:00 形式
          m, s = parts
          t = "#{m}m#{s}s"
        else
          # それ以外（通常は来ないはず）
          t = original_t
        end

        "[#{original_t}](https://youtu.be/#{youtube_id}?t=#{t}) &nbsp; "
    end
  end
end
