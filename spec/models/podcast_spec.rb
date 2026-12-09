require 'rails_helper'

RSpec.describe Podcast, :type => :model do
  # 概要欄の Markdown の書き損じで、画面に記号がそのまま出ないようにする。
  # 例: リンクの題名の | がそのまま入ると、GFM が表として読み、[題名](URL) が崩れて出る（35 回）。
  # 題名の | は \| と書く（public/docs/english.md と同じ）
  describe '概要欄の Markdown' do
    Dir[Rails.root.join('public/podcasts/*.md')].sort.each do |path|
      it "#{File.basename(path)} は崩れずに描ける" do
        html = Kramdown::Document.new(File.read(path), input: 'GFM').to_html
        text = html.gsub(/<[^>]+>/, '')

        expect(html).not_to include('<table')
        expect(text).not_to match(/\]\(https?:/) # リンクにならなかった [題名](URL)
        expect(text).not_to include('**')        # 太字にならなかった **
      end
    end
  end

  before do
    @podcast = create(:podcast)
  end

  describe 'thumbnail' do
    it '一覧用の小さい画像があれば、それを返す' do
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with("public/podcasts/thumbs/#{@podcast.id}.webp") { true }

      expect(@podcast.thumbnail).to eq("/podcasts/thumbs/#{@podcast.id}.webp")
    end

    it '小さい画像が無ければ、表紙を返す' do
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with("public/podcasts/thumbs/#{@podcast.id}.webp") { false }
      allow(@podcast).to receive(:cover) { "/podcasts/#{@podcast.id}.png" }

      expect(@podcast.thumbnail).to eq("/podcasts/#{@podcast.id}.png")
    end
  end

  # instance methods
  it 'path' do
    expect(@podcast.path).to eq("public/podcasts/#{@podcast.id}.md")
  end

  describe 'exist?(offset: 0)' do
    it '\u0000 を含む ⇒ false' do
      allow(@podcast).to receive(:path) { "public/podcasts/\u0000" }

      expect(@podcast.exist?).to eq(false)
    end

    context 'offset 省略' do
      before :each do
        allow(File).to receive(:exist?) { false }
      end

      it 'ファイルあり ⇒ true' do
        allow(File).to receive(:exist?).with("public/podcasts/#{@podcast.id}.md") { true }

        expect(@podcast.exist?).to eq(true)
      end

      it 'ファイルなし ⇒ false' do
        expect(@podcast.exist?).to eq(false)
      end
    end

    context 'offset 指定' do
      before :each do
        allow(File).to receive(:exist?) { false }
      end

      it 'ファイルあり ⇒ true' do
        allow(File).to receive(:exist?).with("public/podcasts/#{@podcast.id + 1}.md") { true }

        expect(@podcast.exist?(offset: 1)).to eq(true)
      end

      it 'ファイルなし ⇒ false' do
        expect(@podcast.exist?(offset: 1)).to eq(false)
      end
    end
  end

  describe 'content' do
    before :each do
      @content_body = "Podcast Title\n収録日: 2019/05/10\n概要説明..."
      allow(File).to receive(:read) { @content_body }
    end

    it 'ファイル存在 ⇒ ファイルから読み込み' do
      allow(@podcast).to receive(:exist?) { true }

      expect(@podcast.content).to eq(@content_body)
    end

    it 'ファイルなし ⇒ 空文字列' do
      allow(@podcast).to receive(:exist?) { false }

      expect(@podcast.content).to eq('')
    end
  end
end
