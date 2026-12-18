# frozen_string_literal: true

# 樣式表網址加上 Sass 原始檔的雜湊（_includes/head.html 的 ?v=）。
# 正式站的 CSS 快取 4 小時、HTML 只快取 10 分鐘，網址不變時，回訪讀者會拿到新 HTML 配快取裡的舊 CSS。
# 用原始檔而不用建置時間：樣式沒改時網址不變，tools/diff-site.rb 比得出差異。

require 'digest'

Jekyll::Hooks.register :site, :after_reset do |site|
  sources = Dir.glob(File.join(site.source, '_sass', '**', '*.scss')).sort
  sources << File.join(site.source, 'assets', 'css', 'jekyll-theme-chirpy.scss')
  site.config['css_version'] = Digest::SHA256.hexdigest(sources.map { |path| File.binread(path) }.join)[0, 8]
end
