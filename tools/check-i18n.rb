#!/usr/bin/env ruby
#
# 檢查非預設語系的建置成品，確認網址都指向該語系。
#
# _plugins/i18n-hook.rb 以精確字串比對改寫輸出，Chirpy 或 jekyll-seo-tag 改了輸出格式時
# 會靜默失效，html-proofer 也看不出來，所以這裡只看成品，不看 hook 怎麼做。
#
# Usage: ruby tools/check-i18n.rb [site_dir]
#   site_dir 是放 <lang>/ 的目錄，即 _site 加上 baseurl，預設 _site

require 'cgi'
require 'json'
require 'uri'
require 'yaml'

config = YAML.load_file(File.expand_path('../_config.yml', __dir__))
newsletter = YAML.load_file(File.expand_path('../_data/newsletter.yml', __dir__))
site_dir = ARGV.fetch(0, '_site')
baseurl = config['baseurl'].to_s
origin = "#{ config['url'] }#{ baseurl }"
failures = []
pinned = ->(s) { s.scan(%r{<article\b.*?</article>}m).select { |card| card.match?(/<div class="pin[ "]/) }.map { |card| card[%r{href="[^"]*/posts/([^/"]+)/"}, 1] }.sort }
default_pinned = pinned[File.read("#{ site_dir }/blog/index.html")]

(config['languages'] - [config['default_lang']]).each do |lang|
  root = "#{ site_dir }/#{ lang }"
  html = Dir["#{ root }/**/*.html"].sort
  # 檔案路徑對應的本頁網址；含非 ASCII 字元的網址在輸出中是百分比編碼，比對前先解碼
  local_url = ->(file) { "#{ origin }/#{ lang }#{ file.delete_prefix(root).delete_suffix('index.html') }" }
  is_local_page = ->(url, file) { URI.decode_uri_component(url) == local_url[file] }
  is_local_prefix = ->(url, _) { url.start_with?("#{ origin }/#{ lang }/", "#{ origin }/assets/") }
  # 中繼資料只在 <head>，文章內文的程式碼區塊可能引用同樣的字串；HTML 壓縮會省略 </head>，所以截到 <body>
  head = ->(s) { s[%r{<head>.*?<body>}m].to_s }

  # [說明, 檔案, 從內容取出要檢查的網址, 每個網址應滿足的條件]
  checks = [
    ['og:url', html, ->(s) { head[s].scan(/property="og:url" content="([^"]*)"/).flatten }, is_local_page],
    ['JSON-LD @id', html, ->(s) { head[s].scan(/"@id":"([^"]*)"/).flatten }, is_local_page],
    # 只取最外層的 url；author、image 的 url 不屬於本頁，BreadcrumbList 與 FAQPage 沒有 url
    ['JSON-LD url', html,
     ->(s) { s.scan(%r{<script type="application/ld\+json">(.*?)</script>}m).map { |(json)| JSON.parse(json) }.reject { |d| %w(BreadcrumbList FAQPage).include?(d['@type']) }.map { |d| d['url'] } },
     is_local_page],
    ['JSON-LD 麵包屑網址', html,
     ->(s) { s.scan(%r{<script type="application/ld\+json">(.*?)</script>}m).map { |(json)| JSON.parse(json) }.select { |d| d['@type'] == 'BreadcrumbList' }.flat_map { |d| d['itemListElement'].filter_map { |i| i['item'] } } },
     ->(url, _) { url.start_with?("#{ origin }/#{ lang }/") }],
    ['JSON-LD 作者網址', html,
     ->(s) { s.scan(%r{<script type="application/ld\+json">(.*?)</script>}m).flat_map { |(json)| JSON.parse(json).then { |d| [d.dig('author', 'url'), d.dig('publisher', 'url'), (d['mainEntity'].is_a?(Hash) ? d['mainEntity']['url'] : nil)] } }.compact },
     ->(url, _) { url.start_with?("#{ origin }/#{ lang }/") }],
    ['分享按鈕網址', html,
     ->(s) { s.scan(/#{ Regexp.escape(CGI.escape(origin)) }[\w.~%-]*/).map { |u| CGI.unescape(u) } },
     is_local_page],
    ['search.json 路徑', html, ->(s) { s.scan(%r{[^'"\s]*/assets/js/data/search\.json}) },
     ->(url, _) { url == "#{ baseurl }/#{ lang }/assets/js/data/search.json" }],
    ['search.json 文章網址', Dir["#{ root }/assets/js/data/search.json"],
     ->(s) { s.scan(/"url": "([^"]*)"/).flatten }, ->(url, _) { url.start_with?("#{ baseurl }/#{ lang }/") }],
    ['電子報表單', html,
     ->(s) { s.scan(%r{<form[^>]*\bnewsletter-form\b.*?</form>}m).map { |form| form[/name="l" value="([^"]*)"/, 1] } },
     ->(value, _) { value == newsletter.fetch(lang) && value != newsletter.fetch(config['default_lang']) }],
    # 只讀 <button> 上的屬性：文章的程式碼範例也寫了 data-request-options，渲染後是跳脫過的文字
    ['AI 搜尋的文章範圍', html,
     ->(s) { s.scan(/<button\b[^>]*\bdata-request-options="([^"]*)"/).map { |(json)| JSON.parse(CGI.unescapeHTML(json)).dig('body', 'ai_search_options', 'retrieval', 'filters', 'folder') } },
     ->(folder, _) { folder == { '$gte' => "#{ origin }/#{ lang }/posts/", '$lt' => "#{ origin }/#{ lang }/posts0" } }],
    *%w(feed.xml sitemap.xml llms.txt).map do |name|
      [name, Dir["#{ root }/#{ name }"], ->(s) { s.scan(/#{ Regexp.escape(origin) }[^"'<>\s]*/) }, is_local_prefix]
    end,
    # 文章內文引用的網址要維持原樣，只看每篇的 Source 行
    ['llms-full.txt 的文章網址', Dir["#{ root }/llms-full.txt"], ->(s) { s.scan(/^Source: (\S+)/).flatten },
     ->(url, _) { url.start_with?("#{ origin }/#{ lang }/posts/") }]
  ]

  summary = checks.map do |desc, files, extract, valid|
    urls = files.flat_map { |file| extract[File.read(file)].map { |url| [file, url] } }
    urls.reject { |file, url| valid[url, file] }.each { |file, url| failures << "#{ file }: #{ desc } #{ url }" }
    failures << "#{ root }: 沒有找到任何 #{ desc }" if urls.empty?
    "#{ desc } #{ urls.size }"
  end
  failures << "#{ root }/robots.txt: 非預設語系不該輸出 robots.txt" if File.exist?("#{ root }/robots.txt")
  failures << "#{ root }/blog/index.html: 置頂的文章與預設語系不同，三個語系的檔案都要設 pin: true" unless pinned[File.read("#{ root }/blog/index.html")] == default_pinned
  puts "#{ lang }: #{ html.size } 個 HTML，#{ summary.join('、') }"
end

abort failures.join("\n") unless failures.empty?
