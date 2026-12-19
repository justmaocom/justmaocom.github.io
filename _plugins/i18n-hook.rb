#!/usr/bin/env ruby
#
# 補齊 jekyll-polyglot 沒處理、但 Chirpy 需要的多語系細節。
#
# polyglot 以各語系各跑一次完整建置，非預設語系輸出到 /<lang>/ 之下，
# 並只把輸出裡 href="..." 形式的站內網址補上語系前綴。其餘網址在產生的地方就帶上前綴，
# 前綴只在這裡決定一次（site.config['lang_prefix']，Liquid 讀 site.lang_prefix）：
#
# - 渲染前把每頁的 canonical_url 設成本語系網址，jekyll-seo-tag 拿它輸出 canonical、og:url
#   與 JSON-LD 的 url、mainEntityOfPage.@id
# - 作者的網址（_config.yml 與 _data/authors.yml 的 url，指向「關於」頁）改指同語系那份
# - 分享按鈕、search.json、articles.json、文章搜尋欄、AI 搜尋與舊分頁轉址的樣板自己加上 site.lang_prefix
# - seo-hook 與 markdown-hook 自己組的網址也讀這個前綴
#
# sitemap 的樣板在 jekyll-sitemap gem 裡，產生時加不了前綴，所以渲染完替 feed.xml、sitemap.xml、llms.txt
# 等非 HTML 輸出的站內絕對網址補上前綴；共用資源（assets/…）與已帶前綴的不動。
#
# 非預設語系不輸出 robots.txt：爬蟲只讀網域根目錄那一份。_config.yml 的 exclude_from_localization
# 擋掉本 repo 的 assets/robots.txt 之後，jekyll-sitemap 發現站台沒有 robots.txt 會自己產生一份，
# 所以要等產生器跑完再移除。
#
# 另外依 _config.yml 的 i18n_site，替各語系覆寫 title、home_title、alternate_name、tagline、description。

module I18nHook

  # parallel_localization: false 時各語系共用同一份 site.config，所以每次都從原值重算
  SITE_KEYS = %w(title home_title alternate_name tagline description author).freeze

  module_function

  def local_url(site, path)
    "#{ site.config['url'] }#{ site.baseurl }#{ site.config['lang_prefix'] }#{ path }"
  end

  def localize_site_info(site)
    site.config['lang_prefix'] = site.active_lang == site.default_lang ? '' : "/#{ site.active_lang }"
    original = (site.config['i18n_site_original'] ||= site.config.slice(*SITE_KEYS))
    overrides = site.config.dig('i18n_site', site.active_lang) || {}
    SITE_KEYS.each do |key|
      site.config[key] = overrides.fetch(key, original[key])
    end

    # 頁面的作者讀 _config.yml，文章讀 _data/authors.yml
    site.config['author'] = localize_author(site, site.config['author'])
    site.data['authors']&.transform_values! { |author| localize_author(site, author) }
  end

  def localize_author(site, author)
    origin = "#{ site.config['url'] }#{ site.baseurl }"
    url = author['url'].to_s if author.is_a?(Hash)
    return author unless url&.start_with?("#{ origin }/")

    author.merge('url' => local_url(site, url.delete_prefix(origin)))
  end

  def localize_canonical(site)
    (site.pages + site.documents).each do |doc|
      doc.data['canonical_url'] ||= local_url(site, doc.url)
    end
  end

  def drop_robots(site)
    site.pages.reject! { |page| page.url == '/robots.txt' }
  end

  def localize_output(site, doc)
    return if doc.output_ext == '.html' || doc.output.nil? || doc.output.empty?

    origin = "#{ site.config['url'] }#{ site.baseurl }"
    skip = "(?!(?:#{ site.languages.map { |l| Regexp.escape(l) }.join('|') })/)(?!assets/)"
    doc.output = doc.output.gsub(%r{(#{ Regexp.escape(origin) }/)#{ skip }}, "\\1#{ site.active_lang }/")
  end

end

Jekyll::Hooks.register :site, :post_read do |site|
  I18nHook.localize_site_info(site)
end

Jekyll::Hooks.register :site, :pre_render do |site|
  I18nHook.localize_canonical(site)
  I18nHook.drop_robots(site) unless site.active_lang == site.default_lang
end

Jekyll::Hooks.register :site, :post_render do |site|
  next if site.active_lang == site.default_lang

  (site.collections.values.flat_map(&:docs) + site.pages).each do |doc|
    I18nHook.localize_output(site, doc)
  end
end
