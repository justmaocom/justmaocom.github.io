# frozen_string_literal: true

# versioned 濾鏡：本站 CSS、JS 的網址加上原始檔雜湊的前 8 碼（?v=）。
#   {{ '/assets/js/post.js' | versioned | relative_url }}
# 正式站的 CSS、JS 快取 4 小時、HTML 只快取 10 分鐘，網址不變時，回訪讀者會拿到新 HTML 配快取裡的舊檔案。
# 用原始檔而不用建置時間：檔案沒改時網址不變，tools/diff-site.rb 比得出差異。
# 樣式表由 Sass 編譯而來，雜湊同名的 .scss 入口與整個 _sass/。路徑寫錯時讀檔失敗，建置直接中止。

require 'digest'

module AssetVersionFilter
  CACHE = {}

  def versioned(path)
    CACHE[path] ||= begin
      source = @context.registers[:site].source
      file = File.join(source, path)
      files = [file]
      files = Dir.glob(File.join(source, '_sass', '**', '*.scss')).sort << file.sub(/\.css\z/, '.scss') if path.end_with?('.css')
      "#{path}?v=#{Digest::SHA256.hexdigest(files.map { |f| File.binread(f) }.join)[0, 8]}"
    end
  end
end

# jekyll serve 每次重新建置都重算
Jekyll::Hooks.register(:site, :after_reset) { AssetVersionFilter::CACHE.clear }
Liquid::Template.register_filter(AssetVersionFilter)
