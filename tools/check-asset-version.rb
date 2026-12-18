# frozen_string_literal: true

require 'jekyll'
require_relative '../_plugins/asset-version-filter'

Site = Data.define(:source, :config)

def asset_urls(skin: 'cat', theme_mode: nil)
  site = Site.new(File.expand_path('..', __dir__), { 'skin' => skin, 'theme_mode' => theme_mode })
  Jekyll::Hooks.trigger(:site, :after_reset, site)

  %w[/assets/css/jekyll-theme-chirpy.css /assets/js/common.js].map do |path|
    Liquid::Template.parse('{{ path | versioned }}').render!({ 'path' => path }, registers: { site: site })
  end
end

default = asset_urls
dark = asset_urls(theme_mode: 'dark')
light = asset_urls(theme_mode: 'light')
xmas = asset_urls(skin: '2026-xmas')

abort '相同設定重建後，資源網址不一致' unless asset_urls == default
abort '切換 theme_mode 時，CSS 版本沒有更新' unless [default, dark, light].map(&:first).uniq.size == 3
abort '切換 skin 時，CSS 版本沒有更新' if default.first == xmas.first
abort '切換 theme_mode 或 skin 不應改變 JS 版本' unless [default, dark, light, xmas].map(&:last).uniq.one?

puts 'Asset version checks passed.'
