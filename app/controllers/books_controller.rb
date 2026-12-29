class BooksController < ApplicationController
  # NOTE: The following URLs are hard-coded by published books.
  # And the books are just a few, so not a big problem for now.
  # https://github.com/coderdojo-japan/coderdojo.jp/pull/1696

  # GET /sotechsha[2]
  def sotechsha1_index; render_html("books/sotechsha1/index"); end
  def sotechsha2_index; render_html("books/sotechsha2/index"); end

  # GET /sotechsha[2]/:page
  def sotechsha1_show; render_book_page(params); end
  def sotechsha2_show; render_book_page(params); end

  private

  def render_book_page(params)
    book_title = params[:action].split('_').first
    Book.exist?(book_title, params[:page]) ?
      render_html("books/#{book_title}/#{params[:page]}") :
      redirect_to("/#{book_title}", flash: { warning: '該当するページが見つかりませんでした 💦'} )
  end

  # テンプレートを明示した render は、形式が合わないと UnknownFormat ではなく
  # ActionView::MissingTemplate を投げて 500 になる（/sotechsha.md など）。
  # 書籍のページは HTML しか無いので、それ以外の形式は 406 にする。
  def render_html(template)
    respond_to { |format| format.html { render(template) } }
  end
end
