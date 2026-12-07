require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module CoderdojoJp
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # image_tag の画像は、HTML 標準の loading="lazy" で遅延読み込みする。
    # 画面の最初に見える画像（カバー画像など）は、ビューで loading: 'eager' を指定する
    config.action_view.image_loading = 'lazy'

    # 添付ファイルを使わず画像も加工しないので、加工の仕組みを切る。
    # 有効なままだと image_processing gem が無いという WARN が起動のたびに出る（spec/active_storage_spec.rb）
    config.active_storage.variant_processor = :disabled

    # ActionCable を使っていないので、rails/all が自動で作る /cable の入口を作らない。
    # 開けたままだと、WebSocket の実装の脆弱性が外から届く（spec/requests/action_cable_mount_spec.rb）
    config.action_cable.mount_path = nil

    # Active Storage を使っていない（添付ファイルもテーブルも無い）ので、rails/all が自動で作る
    # /rails/active_storage/* の入口を作らない。直接アップロードの POST がテーブル無しで 500 になる（spec/requests/active_storage_routes_spec.rb）
    config.active_storage.draw_routes = false

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Timezone
    config.time_zone = 'Asia/Tokyo'

    # Default I18n locale
    config.i18n.default_locale = :ja

    # Fixture paths
    config.fixture_paths = [Rails.root.join('spec/fixtures')]

    # HTML と JSON を gzip して返す。Heroku のルーターは応答を圧縮しない。
    # assets は gzip 済みのファイルを ActionDispatch::Static が返すので、対象は HTML と JSON に絞る。
    # Static は public_file_server が無効な環境では積まれないため、どの環境にもある Rack::Sendfile の後ろに置く。
    # Rack::ETag より外側に置くこと。内側だと gzip の時刻が入った本文で ETag を計算し、304 が返らなくなる
    config.middleware.insert_after Rack::Sendfile, Rack::Deflater, include: %w[text/html application/json]
  end
end
