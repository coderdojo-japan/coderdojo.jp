require 'rails_helper'

RSpec.describe 'Podcasts', type: :request do
  describe 'GET /podcasts.json' do
    let!(:older) { create(:podcast, title: 'DojoCast 1', enclosure_url: 'https://ccc.ddd/1.mp3', published_date: Date.new(2019, 4, 1)) }
    let!(:newer) { create(:podcast, title: 'DojoCast 2', enclosure_url: 'https://ccc.ddd/2.mp3', published_date: Date.new(2019, 5, 1)) }

    it '新しい順の一覧を JSON で返す' do
      get '/podcasts.json'
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq 'application/json'
      expect(response.parsed_body.map { it['title'] }).to eq ['DojoCast 2', 'DojoCast 1']
    end

    # 公開した JSON は、ほかから使われると項目を消せなくなる。出す項目を明示して固定する
    # （表の全カラムをそのまま出すと、表を変えるたびに外向きの変更になる）
    it '決めた項目だけを返す' do
      get '/podcasts.json'
      expect(response.parsed_body.first.keys).to match_array %w[id title description published_date duration url audio_url]
      expect(response.parsed_body.first).to include('url' => "http://www.example.com/podcasts/#{newer.id}",
                                                   'audio_url' => 'https://ccc.ddd/2.mp3',
                                                   'published_date' => '2019-05-01')
    end
  end
end
