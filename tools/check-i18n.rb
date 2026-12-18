#!/usr/bin/env ruby
#
# 逐頁檢查三語 HTML，另檢查非預設語系的搜尋索引、feed、sitemap 與 llms 檔案，確認網址都指向該語系。
#
# _plugins/i18n-hook.rb 以精確字串比對改寫輸出，Chirpy 或 jekyll-seo-tag 改了輸出格式時
# 會靜默失效，html-proofer 也看不出來，所以這裡只看成品，不看 hook 怎麼做。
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
failures = []
pinned = ->(s) { s.scan(%r{<article\b.*?</article>}m).select { |card| card.match?(/<div class="pin[ "]/) }.map { |card| card[%r{href="[^"]*/posts/([^/"]+)/"}, 1] }.sort }
default_blog = "#{site_dir}/blog/index.html"
default_pinned = pinned[File.read(default_blog)] if File.file?(default_blog)
share_count = YAML.load_file(File.expand_path('../_data/share.yml', __dir__)).fetch('platforms').size

config['languages'].each do |lang|
  prefix = lang == config['default_lang'] ? '' : "/#{lang}"
  root = "#{site_dir}#{prefix}"
  local_origin = "#{origin}#{prefix}"
  folder = { '$gte' => "#{local_origin}/posts/", '$lt' => "#{local_origin}/posts0" }

  html_count = SitePage.each(root, lang, config, failures) do |page|
    # FAQPage 由 check-seo 對照 front matter，不算進主體或麵包屑的數量。
    scripts = page.head.css('script[type="application/ld+json"]')
    data = scripts.filter_map do |script|
      node = JSON.parse(script.text, allow_duplicate_key: false)
      failures << "#{page.file}: JSON-LD 應為物件" unless node.is_a?(Hash)
      node if node.is_a?(Hash)
    rescue JSON::ParserError => e
      failures << "#{page.file}: JSON-LD #{e.message}"
      nil
    end
    main = data.reject { |d| %w[BreadcrumbList FAQPage].include?(d['@type']) }
    page.check('JSON-LD url', main) { |d| page.local?(d['url']) }
    primary = main.first.to_h
    people = page.path == '/about/' ? ['mainEntity'] : ['author']
    people << 'publisher' if page.post?
    %w[author publisher mainEntity].each do |key|
      # FAQPage 的 mainEntity 是問答陣列，只有 ProfilePage 的是作者物件。
      objects = data.filter_map { |d| d[key] if d[key].is_a?(Hash) }
      page.check("JSON-LD #{key}.url", objects, people.include?(key) ? 1 : 0) do |person|
        person['url'] == "#{local_origin}/about/" && primary[key] == person
      end
    end
    # 所有 JSON-LD 合計只有文章的 mainEntityOfPage 可有一個 @id。
    ids = scripts.flat_map { |script| script.text.scan(/"@id"\s*:/) }
    page.check('JSON-LD @id', ids, page.post? ? 1 : 0) do
      entity = primary['mainEntityOfPage']
      entity.is_a?(Hash) && page.local?(entity['@id'])
    end
    crumbs = data.select { |d| d['@type'] == 'BreadcrumbList' }
    page.check('JSON-LD BreadcrumbList', crumbs, page.post? ? 1 : 0) do |d|
      items = d['itemListElement']
      items.is_a?(Array) && items.size >= 2 && items.last.is_a?(Hash) && !items.last.key?('item') &&
        items[0...-1].all? do |item|
          item.is_a?(Hash) && item['item'].to_s.start_with?("#{local_origin}/")
        end
    end

    # 只看實際的控制項，文章的程式碼範例也可能出現相同字串。
    buttons = page.doc.css('.share-icons a, .share-icons share-to-mastodon')
    page.check('分享按鈕網址', buttons, page.post? ? share_count : 0) do |node|
      link = node['href'] || node['url']
      link.to_s.scan(/#{Regexp.escape(CGI.escape(origin))}[\w.~%-]*/).map { |u| CGI.unescape(u) } == [page.url]
    end
    search = page.path == '/' || page.path.match?(%r{\A/blog/(?:page\d+/)?\z})
    page.check('search.json 路徑', page.doc.css('#post-search'), search ? 1 : 0) do |node|
      node['data-index'] == "#{baseurl}#{prefix}/assets/js/data/search.json"
    end
    subscribe = %w[/ /newsletter/].include?(page.path)
    page.check('電子報表單', page.doc.css('form.newsletter-form'), subscribe ? 1 : 0) do |form|
      inputs = form.css('input[name="l"]')
      inputs.size == 1 && inputs.first['value'] == newsletter.fetch(lang) &&
        (prefix.empty? || inputs.first['value'] != newsletter.fetch(config['default_lang']))
    end
    page.check('AI 搜尋的文章範圍', page.doc.css('button[data-request-options]')) do |button|
      options = JSON.parse(button['data-request-options'])
      options.is_a?(Hash) && options.dig('body', 'ai_search_options', 'retrieval', 'filters', 'folder') == folder
    rescue JSON::ParserError, TypeError
      false
    end
  end
  puts "#{lang}: 逐頁檢查 #{html_count} 個 HTML"
  next if prefix.empty?

  is_local_prefix = ->(url, _) { url.start_with?("#{local_origin}/", "#{origin}/assets/") }
  # [說明, 檔案, 從內容取出要檢查的網址, 每個網址應滿足的條件]
  checks = [
    ['search.json 文章網址', Dir["#{ root }/assets/js/data/search.json"],
     ->(s) { s.scan(/"url": "([^"]*)"/).flatten }, ->(url, _) { url.start_with?("#{ baseurl }/#{ lang }/") }],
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
  blog = "#{root}/blog/index.html"
  if File.file?(blog) && pinned[File.read(blog)] != default_pinned
    failures << "#{blog}: 置頂的文章與預設語系不同，三個語系的檔案都要設 pin: true"
  end
  puts "#{ lang }: #{ summary.join('、') }"
end

abort failures.join("\n") unless failures.empty?
