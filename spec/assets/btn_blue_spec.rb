require 'rails_helper'

# 青いボタン（.btn-blue）は、押した後（:focus・:visited・:active）も白い文字のままにする。
# 以前は存在しないプロパティ font-color で書いていて効かず、押すと Bootstrap の a:focus の濃い青の文字が
# 青い背景に乗って読みにくくなっていた
RSpec.describe 'application.css の .btn-blue' do
  let(:source) { Rails.application.assets.find_asset('application.css').to_s }

  def declarations(selector)
    source.scan(/([^{}]+)\{([^}]*)\}/).filter_map { |selectors, body|
      body if selectors.split(',').map(&:strip).include?(selector)
    }.join(';')
  end

  it '押した後も白い文字のままにする' do
    %w(:focus :visited :active).each do |state|
      expect(declarations(".btn-blue#{state}")).to match(/(\A|;)\s*color:\s*#fff\b/i), state
    end
  end

  # :focus と :hover は詳細度が同じなので、後に書いた方が勝つ。押した後に乗せた時も、白い背景に青い文字にする
  it ':hover は押した後の色より後に書く' do
    expect(source.rindex(/\.btn-blue:hover\s*\{/)).to be > source.rindex(/\.btn-blue:focus[\s,{]/)
  end

  it 'CSS に無いプロパティ font-color を使わない' do
    Dir[Rails.root.join('app/assets/stylesheets/**/*.{css,scss}')].each do |path|
      expect(File.read(path)).not_to match(/(^|[\s;{])font-color\s*:/), path
    end
  end
end
