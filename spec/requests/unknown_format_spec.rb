require 'rails_helper'

# HTML しか返さないアクションに .json でアクセスすると 500 になっていた。
# クローラーが .json を試すたびに Airbrake へ通知が飛び、本物のエラーが埋もれる。
# 形式が合わないだけなのでサーバエラーではなく 406 を返す。
# cf. https://github.com/coderdojo-japan/coderdojo.jp/pull/1887
RSpec.describe '対応していない形式でのリクエスト', type: :request do
  # test 環境は consider_all_requests_local が true で exceptions_app を通らない。
  # そのままだとエラーページの描画不備を検出できず、本番だけ 500 になる。
  # 実際 PR #1888 / #1891 / #1893 の 3 件を、この spec は通したまま見逃した。
  include Rambulance::TestHelper

  # respond_to を持たない（HTML 専用の）アクション
  %w[
    /dojos/activity.json
    /docs.json
    /kata.json
  ].each do |path|
    it "#{path} は 406 を返す（500 にしない）" do
      with_exceptions_app { get path }
      expect(response).to have_http_status(:not_acceptable)
    end
  end

  # /podcasts/:id は show 内で render_to_string(partial:) を呼ぶ。
  # render_to_string はリクエストの形式を引き継ぐため、.jpg でアクセスされると
  # _youtube_embed.jpeg.* を探しに行き ActionView::MissingTemplate で 500 になる。
  # cf. https://github.com/coderdojo-japan/coderdojo.jp/pull/1888
  describe '/podcasts/:id' do
    # content は DB のカラムではなく public/podcasts/<id>.md を読む実装のため、
    # YouTube 埋め込みを含む実ファイルがある id を使って再現する。
    let!(:episode) { create(:podcast, id: 14) }

    # 14.md から YouTube 埋め込みが消えると render_to_string を通らなくなり、
    # このテストは通ったまま回帰を検出しなくなる。前提を明示しておく。
    it '前提: 14.md に YouTube 埋め込みが含まれる' do
      expect(File.read(Rails.root.join('public/podcasts/14.md')))
        .to match(Podcast::REGEX_YOUTUBE_ID)
    end

    # public/podcasts/<id>.png はカバー画像として実在し、静的ファイルとして
    # 配信される（本番でも 200 image/png）。ここでは扱わない。
    %w[.jpg .json].each do |ext|
      it "#{ext} でのアクセスは 406 を返す（500 にしない）" do
        with_exceptions_app { get "/podcasts/14#{ext}" }
        expect(response).to have_http_status(:not_acceptable)
      end
    end

    it 'HTML でのアクセスは従来どおり 200 を返す' do
      with_exceptions_app { get '/podcasts/14' }
      expect(response).to have_http_status(:ok)
    end
  end

  it 'HTML でのアクセスは従来どおり 200 を返す' do
    with_exceptions_app { get '/dojos/activity' }
    expect(response).to have_http_status(:ok)
  end

  # BooksController は render("books/...") でテンプレートを明示する。
  # 明示した render は形式が合わないと UnknownFormat ではなく
  # ActionView::MissingTemplate を投げるため、クローラーが Markdown を
  # 求めると 500 になっていた（Accept: text/markdown や /sotechsha.md）。
  describe '書籍のページ' do
    %w[/sotechsha /sotechsha2 /sotechsha/1 /sotechsha2/1].each do |path|
      it "#{path}.md は 406 を返す（500 にしない）" do
        with_exceptions_app { get "#{path}.md" }
        expect(response).to have_http_status(:not_acceptable)
      end

      it "#{path} を Accept: text/markdown で求めても 406 を返す" do
        with_exceptions_app { get path, headers: { 'Accept' => 'text/markdown' } }
        expect(response).to have_http_status(:not_acceptable)
      end

      it "#{path} の HTML は従来どおり 200 を返す" do
        with_exceptions_app { get path }
        expect(response).to have_http_status(:ok)
      end
    end
  end

  # rambulance はエラーページを描画できないときの保険として
  # request.formats に text/plain を足す。ところが :md を
  # `Mime::Type.register 'text/markdown', :md, %w( text/plain )` と登録すると
  # text/plain が :md の別名になり、Mime::Type.lookup('text/plain') が
  # :text ではなく :md を返す。その結果この保険が働かず、html と json 以外の
  # 形式（.jpg など）でのアクセスがすべて 500 になっていた。
  # cf. https://github.com/coderdojo-japan/coderdojo.jp/pull/1893
  describe 'エラーページ描画の保険' do
    it "text/plain は :text に解決される（:md の別名にしない）" do
      expect(Mime::Type.lookup('text/plain').symbol).to eq :text
    end

    it ':md は text/markdown として使える' do
      expect(Mime::Type.lookup('text/markdown').symbol).to eq :md
    end
  end
end
