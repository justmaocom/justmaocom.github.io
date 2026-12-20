#!/usr/bin/env ruby
#
# 逐頁檢查三語 HTML，另檢查非預設語系的搜尋索引、feed、sitemap、llms 檔案與 articles.json，確認網址都指向該語系。
#
# 語系前綴由 polyglot、_plugins/ 的 hook 與樣板分頭補上，漏了一處 html-proofer 也看不出來，
# 所以這裡只看成品，不看前綴從哪裡補上。
#
# Usage: ruby tools/check-i18n.rb [site_dir]
#   site_dir 是放 <lang>/ 的目錄，即 _site 加上 baseurl，預設 _site

require 'bundler/setup'
require 'cgi'
require 'json'
require 'yaml'
require_relative 'site-page'

config = YAML.load_file(File.expand_path('../_config.yml', __dir__))
newsletter = YAML.load_file(File.expand_path('../_data/newsletter.yml', __dir__))
site_dir = ARGV.fetch(0, '_site')
baseurl = config['baseurl'].to_s
origin = "#{ config['url'] }#{ baseurl }"
check = SiteCheck.new(site_dir, config)
pinned = ->(s) { s.scan(%r{<article\b.*?</article>}m).select { |card| card.match?(/<div class="pin[ "]/) }.map { |card| card[%r{href="[^"]*/posts/([^/"]+)/"}, 1] }.sort }
default_pinned = check.page("#{site_dir}/blog/index.html")&.then { |page| pinned[page.text] }
share_count = YAML.load_file(File.expand_path('../_data/share.yml', __dir__)).fetch('platforms').size
locales = config['languages'].to_h { |lang| [lang, YAML.load_file(File.expand_path("../_data/locales/#{lang}.yml", __dir__))] }
# 順序就是語系選單的順序，所以比對成 [語系, 字串] 陣列
switcher = locales.map { |lang, locale| [lang, locale.fetch('language')] }

config['languages'].each do |lang|
  prefix = lang == config['default_lang'] ? '' : "/#{lang}"
  root = "#{site_dir}#{prefix}"
  local_origin = "#{origin}#{prefix}"
  folder = { '$gte' => "#{local_origin}/posts/", '$lt' => "#{local_origin}/posts0" }
  about = "#{local_origin}/about/"
  unless prefix.empty?
    check.expect('_data/newsletter.yml', "#{lang} 的清單 UUID", newsletter.fetch(lang), Not[newsletter.fetch(config['default_lang'])])
  end

  html_count = check.each_page(lang) do |page|
    check.guard(page.file, 'JSON-LD') do
      data = page.json_ld
      # FAQPage 由 check-seo 對照 front matter，不算進主體或麵包屑的數量。
      main = data.reject { |d| %w[BreadcrumbList FAQPage].include?(d['@type']) }
      page.check('JSON-LD url', main, page.url) { |d| URI.decode_uri_component(d['url'].to_s) }
      primary = main.first.to_h
      people = page.path == '/about/' ? ['mainEntity'] : ['author']
      people << 'publisher' if page.post?
      %w[author publisher mainEntity].each do |key|
        # FAQPage 的 mainEntity 是問答陣列，只有 ProfilePage 的是作者物件。唯一的那個要在主體上。
        objects = data.filter_map { |d| d[key] if d[key].is_a?(Hash) }
        page.check("JSON-LD #{key}.url", objects, about, count: people.include?(key) ? 1 : 0) { primary.dig(key, 'url') }
      end
      # 所有 JSON-LD 合計只有文章的 mainEntityOfPage 可有一個 @id。
      ids = page.head.css('script[type="application/ld+json"]').flat_map { |script| script.text.scan(/"@id"\s*:/) }
      page.check('JSON-LD @id', ids, page.url, count: page.post? ? 1 : 0) do
        URI.decode_uri_component(primary.dig('mainEntityOfPage', '@id').to_s)
      end
      crumbs = data.select { |d| d['@type'] == 'BreadcrumbList' }
      page.check('JSON-LD BreadcrumbList', crumbs, count: page.post? ? 1 : 0)
      crumbs.each do |d|
        *parents, current = d['itemListElement']
        check.expect(page.file, 'JSON-LD BreadcrumbList 項數', parents.size + 1, 2..)
        check.expect(page.file, 'JSON-LD BreadcrumbList 最後一項的 item', current['item'], nil)
        parents.each { |item| check.expect(page.file, 'JSON-LD BreadcrumbList item', item['item'], StartsWith["#{local_origin}/"]) }
      end
    end

    # 只看實際的控制項，文章的程式碼範例也可能出現相同字串。
    buttons = page.doc.css('.share-icons a, .share-icons share-to-mastodon')
    page.check('分享按鈕網址', buttons, [page.url], count: page.post? ? share_count : 0) do |node|
      (node['href'] || node['url']).to_s.scan(/#{Regexp.escape(CGI.escape(origin))}[\w.~%-]*/).map { |u| CGI.unescape(u) }
    end
    search = page.path == '/' || page.path.match?(%r{\A/blog/(?:page\d+/)?\z})
    page.check('search.json 路徑', page.doc.css('#post-search'), "#{baseurl}#{prefix}/assets/js/data/search.json", count: search ? 1 : 0) do |node|
      node['data-index']
    end
    subscribe = %w[/ /newsletter/].include?(page.path)
    page.check('電子報表單', page.doc.css('form.newsletter-form'), [newsletter.fetch(lang)], count: subscribe ? 1 : 0) do |form|
      form.css('input[name="l"]').map { |input| input['value'] }
    end
    page.check('AI 搜尋的文章範圍', page.doc.css('button[data-request-options]'), folder) do |button|
      JSON.parse(button['data-request-options']).dig('body', 'ai_search_options', 'retrieval', 'filters', 'folder')
    end
    page.check('語系選單字串', page.head.css('script[src*="/assets/js/i18n.js"]'), switcher) do |script|
      JSON.parse(script['data-strings'].to_s).to_a
    end
    page.check('Cookie 同意字串', page.head.css('script[src*="/assets/js/consent.js"]'), locales[lang].fetch('consent')) do |script|
      JSON.parse(script['data-strings'].to_s)
    end
    mermaid = page.doc.at_css('code.language-mermaid') ? 1 : 0
    page.check('Mermaid 放大檢視字串', page.head.css('script[src*="/assets/js/mermaid-zoom.js"]'), locales[lang].fetch('mermaid_zoom'), count: mermaid) do |script|
      JSON.parse(script['data-strings'].to_s)
    end
  end
  puts "#{lang}: 逐頁檢查 #{html_count} 個 HTML"
  next if prefix.empty?

  shared = StartsWith["#{local_origin}/", "#{origin}/assets/"]
  # [說明, 檔案, 從內容取出要檢查的網址, 每個網址的預期]
  checks = [
    ['search.json 文章網址', "#{ root }/assets/js/data/search.json", ->(s) { s.scan(/"url": "([^"]*)"/).flatten }, StartsWith["#{ baseurl }/#{ lang }/"]],
    *%w(feed.xml sitemap.xml llms.txt articles.json).map do |name|
      [name, "#{ root }/#{ name }", ->(s) { s.scan(/#{ Regexp.escape(origin) }[^"'<>\s]*/) }, shared]
    end,
    # 文章內文引用的網址要維持原樣，只看每篇的 Source 行
    ['llms-full.txt 的文章網址', "#{ root }/llms-full.txt", ->(s) { s.scan(/^Source: (\S+)/).flatten }, StartsWith["#{ origin }/#{ lang }/posts/"]]
  ]

  summary = checks.map do |desc, file, extract, expected|
    urls = check.page(file)&.then { |page| extract[page.text] }.to_a
    urls.each { |url| check.expect(file, desc, url, expected) }
    check.fail(root, "沒有找到任何 #{ desc }") if urls.empty?
    "#{ desc } #{ urls.size }"
  end
  check.fail("#{ root }/robots.txt", '非預設語系不該輸出 robots.txt') if File.exist?("#{ root }/robots.txt")
  blog = "#{root}/blog/index.html"
  check.page(blog)&.then do |page|
    check.expect(blog, '置頂的文章與預設語系不同，三個語系的檔案都要設 pin: true', pinned[page.text], default_pinned)
  end
  puts "#{ lang }: #{ summary.join('、') }"
end

check.finish
