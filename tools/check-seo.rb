#!/usr/bin/env ruby
#
# 檢查建置成品的 SEO 輸出。逐頁檢查每個 HTML 的 <head>，其餘規則依功能分組在 rules，
# 另檢查首頁資料指到的文章有沒有三語版本，以及 front matter faq 清單與 FAQPage JSON-LD 是否一致。
#
# _plugins/seo-hook.rb 與 _includes/metadata-hook.html 依賴主題和 jekyll-seo-tag 的輸出格式，
# 格式一變就會靜默失效，所以這裡只看成品。語系網址的檢查在 tools/check-i18n.rb。
#
# Usage: ruby tools/check-seo.rb [site_dir]
#   site_dir 是 _site 加上 baseurl，預設 _site

require 'bundler/setup'
require 'cgi'
require 'json'
require 'time'
require 'uri'
require 'yaml'
require_relative 'site-page'

config = YAML.load_file(File.expand_path('../_config.yml', __dir__))
site_dir = ARGV.fetch(0, '_site')
origin = "#{ config['url'] }#{ config['baseurl'] }"
default_lang = config['default_lang']
tab_files = Dir[File.expand_path('../_tabs/*.md', __dir__)]
tabs = tab_files.map { |file| File.basename(file, '.md') }
# front matter 寫了 noindex 的 tab 不會出現在 sitemap
listed_tabs = tab_files.reject { |file| File.read(file).match?(/^noindex: true$/) }.map { |file| File.basename(file, '.md') }
check = SiteCheck.new(site_dir, config)
author = config.dig('author', 'name')
byline = config.dig('social', 'name')
license = 'https://creativecommons.org/licenses/by/4.0/'
social_preview = "#{ origin }#{ config['social_preview_image'] }"

# 文章會在程式碼區塊展示 HTML 原始碼，所以 <!DOCTYPE 不看已閉合的 fenced code；未閉合的整段保留
def markdown_without_closed_fences(text)
  lines = text.lines
  kept = []
  i = 0
  while i < lines.size
    line = lines[i]
    if (m = line.match(/\A {0,3}(`{3,}|~{3,})(.*)\r?\n?\z/)) && (m[1].start_with?('~') || !m[2].include?('`'))
      close = /\A {0,3}#{Regexp.escape(m[1][0])}{#{m[1].size},}[ \t]*\r?\n?\z/
      j = (i + 1...lines.size).find { |k| lines[k].match?(close) }
      return (kept + lines[i..]).join unless j
      i = j + 1
      next
    end
    kept << line
    i += 1
  end
  kept.join
end

# 首頁（_data/home.yml）指到的文章三個語系都要有檔案。缺譯文時 polyglot 拿繁中原文頂替，建置不會失敗，
# 該語系的首頁就會出現繁中的標題與封面
home = YAML.load_file(File.expand_path('../_data/home.yml', __dir__))
[*home['hubs'].map { |hub| hub['slug'] }, *home['series'].map { |series| series['entry'] }].each do |slug|
  config['languages'].each do |lang|
    dir = lang == default_lang ? '_posts' : "_posts/#{ lang }"
    check.fail('_data/home.yml', "#{ dir } 沒有 #{ slug } 這篇文章") if Dir[File.expand_path("../#{ dir }/[0-9]*-[0-9]*-[0-9]*-#{ slug }.md", __dir__)].none? { |file| File.basename(file) =~ /\A\d{4}-\d{2}-\d{2}-#{ Regexp.escape(slug) }\.md\z/ }
  end
end

title = ->(page) { page.text[%r{<title>(.*?)</title>}m, 1]&.then { |text| CGI.unescapeHTML(text) } }
description = ->(page) { page.text[/<meta name="description" content="([^"]*)"/, 1] }
og = ->(page, name) { page.text[/property="og:#{ name }" content="([^"]*)"/, 1] }

config['languages'].each do |lang|
  root = lang == default_lang ? site_dir : "#{ site_dir }/#{ lang }"
  prefix = lang == default_lang ? '' : "/#{ lang }"
  local = "#{ origin }#{ prefix }"
  suffix = config.dig('i18n_site', lang, 'title') || config['title']
  suffixed = EndsWith[" | #{ suffix }"]
  home_title = config.dig('i18n_site', lang, 'home_title') || config['home_title']
  home_description = check.page("#{ root }/index.html")&.then { |page| description[page] }
  posts = Dir["#{ root }/posts/*/index.html"]
  post_slugs = posts.map { |file| File.basename(File.dirname(file)) }.sort
  # 清單要剛好是每篇文章各一次
  every_post = ->(slugs) {
    { '缺少的文章' => [post_slugs - slugs, []], '多出的文章' => [slugs - post_slugs, []], '重複的文章' => [slugs.select { |slug| slugs.count(slug) > 1 }.uniq, []] }
  }
  article_slug = ->(url) { url.to_s[%r{\A#{ Regexp.escape(local) }/posts/([^/]+)/\z}, 1] }
  articles = ->(page) { JSON.parse(page.text, allow_duplicate_key: false) }

  check.each_page(lang) do |page|
    head = page.head
    page.check('title', head.css('title'), /\S/, &:text)
    %w[author description viewport].each do |name|
      page.check(name, head.css(%(meta[name="#{name}"])), /\S/) { |n| n['content'] }
    end
    %w[og:title og:description og:image].each do |name|
      page.check(name, head.css(%(meta[property="#{name}"])), /\S/) { |n| n['content'] }
    end
    page.check('og:type', head.css('meta[property="og:type"]'), page.post? ? 'article' : 'website') { |n| n['content'] }
    page.check('article:published_time', head.css('meta[property="article:published_time"]'), /\S/, count: page.post? ? 1 : 0) { |n| n['content'] }
    page.check('feed 連結', head.css('link[rel="alternate"][type="application/atom+xml"]'), "#{config['baseurl']}#{prefix}/feed.xml") { |n| n['href'] }
    # 分類名稱不一定能跨語系配對，分類索引 /categories/ 仍有對應頁。
    category = page.path.match?(%r{\A/categories/[^/]+/\z})
    (config['languages'] + ['x-default']).each do |code|
      target = code == 'x-default' ? 'en' : code
      target_prefix = target == default_lang ? '' : "/#{target}"
      page.check("hreflang #{code}", head.css(%(link[rel="alternate"][hreflang="#{code}"])), "#{origin}#{target_prefix}#{page.path}", count: category ? 0 : 1) do |n|
        URI.decode_uri_component(n['href'].to_s)
      end
    end
    page.check('robots', head.css('meta[name="robots"]'), 'noindex, follow') { |n| n['content'] } if page.path.start_with?('/tags/')
  end

  # { 分組 => [[說明, 檔案, ->(page) { { 欄位 => [實際值, 預期值] } }]] }，預期值以 === 比對
  rules = {
    '結構化資料' => [
      ['文章 JSON-LD 的 author', posts,
       ->(page) { page.main_ld.then { |d| { '@type' => [d['@type'], 'BlogPosting'], 'author.name' => [d.dig('author', 'name'), author] } } }],
      ['文章 JSON-LD 的語言與發行者', posts,
       ->(page) { page.main_ld.then { |d| { 'inLanguage' => [d['inLanguage'], lang], 'publisher' => [d['publisher'], d.fetch('author')] } } }],
      ['首頁是 WebSite', ["#{ root }/index.html"],
       ->(page) { { '@type' => [page.main_ld['@type'], 'WebSite'] } }],
      ['tab 頁不是文章', tabs.map { |tab| "#{ root }/#{ tab }/index.html" },
       ->(page) { page.main_ld.then { |d| { '@type' => [d['@type'], Not['BlogPosting']], 'datePublished' => [d['datePublished'], nil] } } }],
      ['「關於」頁是 ProfilePage', ["#{ root }/about/index.html"],
       ->(page) {
         d = page.main_ld
         { '@type' => [d['@type'], 'ProfilePage'], 'mainEntity.name' => [d.dig('mainEntity', 'name'), byline],
           'description' => [d['description'], String], 'mainEntity.description' => [d.dig('mainEntity', 'description'), d['description']] }
       }],
      ['JSON-LD 圖片型別', posts, ->(page) { { '"imageObject" 出現次數' => [page.text.scan('"imageObject"').size, 0] } }],
      # Google 圖片要 contentUrl 加 license 才會顯示授權資訊；授權與頁尾的 CC BY 4.0 標示一致。
      # acquireLicensePage 要等於本頁網址，語系前綴由 check-i18n 的「JSON-LD url」把關
      ['封面圖的授權資訊', posts,
       ->(page) {
         d = page.main_ld
         image = d['image'] or next {}
         { 'image.contentUrl' => [image['contentUrl'], image['url']], 'image.license' => [image['license'], license],
           '頁面的授權連結' => [page.text.include?(%(href="#{ image['license'] }")), true],
           'image.creator' => [image['creator'], d['author']], 'image.creditText' => [image['creditText'], d.dig('author', 'name')],
           'image.copyrightNotice' => [image['copyrightNotice'], "© #{ d['datePublished'][0, 4] } #{ d.dig('author', 'name') }"],
           'image.acquireLicensePage' => [image['acquireLicensePage'], d['url']] }
       }],
      # 首頁 → 分類 → 文章。分類網址要與頁面上的分類連結相同、指向已建置的分類頁；
      # 最後一項沒有 item，名稱與 <title> 相同（seo-tag 的 headline 會把 ' 換成 ’，不能拿來比）
      ['文章的 BreadcrumbList', posts,
       ->(page) {
         lists = page.json_ld.select { |d| d['@type'] == 'BreadcrumbList' }
         items = lists.size == 1 ? lists[0]['itemListElement'] : []
         categories = items[1...-1].to_a
         # 只看文章頁首 .post-path 的分類連結，內文也可能連到分類頁
         links = page.text[%r{class="post-path">.*?</nav>}m].to_s.scan(%r{href="(#{ config['baseurl'] }#{ prefix }/categories/[^"]+)"}).flatten.map { |href| "#{ config['url'] }#{ href }" }
         { '段數' => [lists.size, 1], '項數' => [items.size, 2..], 'position' => [items.map { |i| i['position'] }, (1..items.size).to_a],
           '首頁' => [items.first&.fetch('item', nil), "#{ local }/"], '分類' => [categories.map { |i| i['item'] }, links],
           '不存在的分類頁' => [categories.map { |i| i['item'] }.reject { |url| File.exist?("#{ root }#{ URI.decode_uri_component(url.delete_prefix(local)) }index.html") }, []],
           '最後一項的 item' => [items.last&.fetch('item', nil), nil], '最後一項的 name' => [items.last&.fetch('name', nil), title[page]&.delete_suffix(" | #{ suffix }")] }
       }]
    ],
    '標題與描述' => [
      ['<title> 後綴', Dir["#{ root }/{posts/*,about,archives}/index.html"],
       ->(page) { { 'title' => [title[page], suffixed] } }],
      ['首頁標題', ["#{ root }/index.html"], ->(page) { { 'title' => [title[page], home_title] } }],
      ['文章列表有自己的標題與描述', ["#{ root }/blog/index.html"],
       ->(page) {
         { 'title' => [title[page], Not[home_title]], 'title 後綴' => [title[page], suffixed],
           'description' => [description[page], Not[home_description]], 'og:description' => [og[page, 'description'], description[page]] }
       }],
      ['文章列表分頁的標題帶頁碼', Dir["#{ root }/blog/page*/index.html"],
       ->(page) { { 'title' => [title[page], Not[home_title]], 'title 頁碼' => [title[page], /\d/], 'title 後綴' => [title[page], suffixed] } }],
      # 分頁原本沿用站台描述。頁碼要出現在描述裡，og:description 也要同一句，不能只改 <title>
      ['文章列表分頁有自己的描述', Dir["#{ root }/blog/page*/index.html"],
       ->(page) {
         num = page.text[%r{rel="canonical" href="[^"]*/page(\d+)/"}, 1]
         text = description[page]
         { 'canonical 頁碼' => [num, String], 'description' => [text, Not[home_description]], 'description 頁碼' => [text, /#{ num }/],
           'description 的 :num' => [text, Not[/:num/]], 'og:description' => [og[page, 'description'], text] }
       }],
      # 標題不能只是「分類名稱 | 後綴」，描述不能沿用站台描述
      ['分類頁有自己的標題與描述', Dir["#{ root }/categories/*/index.html"],
       ->(page) {
         { 'title' => [title[page], Not["#{ CGI.unescapeHTML(og[page, 'title']) } | #{ suffix }"]], 'description' => [description[page], Not[home_description]] }
       }],
      ['「彙整」與「分類」頁有自己的描述', %w(archives categories).map { |tab| "#{ root }/#{ tab }/index.html" },
       ->(page) { { 'description' => [description[page], Not[home_description]], 'description 的 :count' => [description[page], Not[/:count/]] } }],
      # 標題不能只是「專案 | 後綴」，描述不能是內文開頭的泛稱
      ['「專案」頁有自己的標題與描述', ["#{ root }/projects/index.html"],
       ->(page) {
         { 'title' => [title[page], Not["#{ CGI.unescapeHTML(og[page, 'title']) } | #{ suffix }"]], 'title 後綴' => [title[page], suffixed],
           'description' => [description[page], Not[home_description]],
           'description 開頭' => [description[page], Not[StartsWith['These are projects', '這裡收錄', '这里收录']]] }
       }]
    ],
    '版面' => [
      # 署名原本連到 social.links 的第一個（X）；文章改由 _data/authors.yml 指定作者後連到「關於」頁
      ['文章署名連到「關於」頁', posts,
       ->(page) { { %(<a href="#{ local }/about/">#{ byline }</a>) => [page.text.include?(%(<a href="#{ local }/about/">#{ byline }</a>)), true] } }],
      # 首頁是 landing：一個 h1、一份訂閱表單、沒有文章卡片；_data/home.yml 缺字串或 slug 寫錯時會留下空的標題、段落或連結
      ['首頁是 landing', ["#{ root }/index.html"],
       ->(page) {
         s = page.text
         landing = s[%r{<div class="home-landing">.*?</main>}m]
         # 搜尋結果的 :count 由 post-search.js 在輸入後代入，其他位置仍需在建置時填好
         landing = landing&.sub(/ data-results="[^"]*"/, '')
         { 'home-landing 區塊' => [landing.nil?, false], '搜尋欄' => [landing.to_s.scan(/id="post-search-input"/).size, 1],
           'h1' => [s.scan(/<h1[\s>]/).size, 1], 'form' => [s.scan(/<form[\s>]/).size, 1], '文章卡片' => [s.include?('class="card-title'), false],
           '空的元素' => [landing.to_s[%r{<(h[1-3]|p|li|a|time|span)\b[^>]*>\s*</\1>}], nil], '沒代入的字串' => [landing.to_s[/:count|:name/], nil] }
       }],
      # 整頁唯一的 h1 是頁面標題，後面要有那一行說明（缺字串或 :count 沒換掉都算失敗）
      ['文章列表只有一個 h1，卡片標題不是 h1', Dir["#{ root }/blog/{,page*/}index.html"],
       ->(page) {
         s = page.text
         { 'h1' => [s.scan(/<h1[\s>]/).size, 1], '標題下的說明' => [s.match?(%r{<h1 class="dynamic-title">[^<]*\S[^<]*</h1>\s*<p>[^<:]*\d[^<:]*</p>}), true],
           '文章卡片' => [s.include?('class="card-title'), true], 'h1 卡片標題' => [s.include?('<h1 class="card-title'), false] }
       }],
      ['置頂標籤有文字', Dir["#{ root }/blog/{,page*/}index.html"],
       ->(page) { { '空的置頂標籤' => [page.text.scan(%r{<div class="pin[ "].*?<span>(.*?)</span>}m).flatten.count { |text| text.strip.empty? }, 0] } }],
      ['分頁連結帶尾斜線', Dir["#{ root }/blog/{,page*/}index.html"],
       ->(page) {
         links = page.text.scan(%r{href="[^"]*/page\d+/?"})
         { '分頁連結' => [links.size, 1..], '沒有尾斜線' => [links.reject { |link| link.end_with?('/"') }, []] }
       }],
      # 主題的 post-paginator.html 把第 1 頁寫死成 /，本站覆寫成文章列表
      ['分頁的第 1 頁連到文章列表', Dir["#{ root }/blog/page*/index.html"],
       ->(page) {
         first = ["#{ config['baseurl'] }#{ prefix }/blog/", "#{ config['baseurl'] }#{ prefix }/"]
         { 'page-link' => [page.text.scan(/class="page-link" href="([^"]*)"/).flatten & first, first.take(1)] }
       }],
      # 主題的 404 頁不在導覽分頁的 collection 裡，改版時被漏掉過。gem 的 <p class="lead"> 要換成一般段落才會進標題區
      ['404 頁沿用導覽分頁的版型', ["#{ root }/404.html"],
       ->(page) {
         { 'index-nav' => [page.text.include?('class="index-nav"'), true],
           'index-hero' => [page.text.match?(%r{<header class="index-hero"><div><h1>[^<]*\S[^<]*</h1><p>[^<]*\S[^<]*</p></div>}), true] }
       }],
      # 沒有封面的文章不會有 preview-img；有的話第一張要立即載入，其餘維持 lazy
      ['第一張封面圖優先載入', Dir["#{ root }/{blog/,posts/*/}index.html"],
       ->(page) {
         cover = page.text[/class="[^"]*\bpreview-img\b[^>]*>\s*<img\b[^>]*>/]
         next { 'preview-img' => [page.text.include?('preview-img'), false] } unless cover

         { 'fetchpriority' => [cover, /fetchpriority="high"/], 'lazy' => [cover, Not[/shimmer|loading="lazy"/]] }
       }],
      # 主題處理 <img> 時曾把 alt 裡的「 /」刪掉；og:image:alt 由 seo-tag 輸出，不經過那段，拿來對照
      ['封面圖的 alt 與 og:image:alt 相同', posts,
       ->(page) {
         alt = og[page, 'image:alt'] or next {}
         { 'alt' => [CGI.unescapeHTML(page.text[/\bpreview-img\b[^>]*>\s*<img\b[^>]*?\balt="([^"]*)"/, 1].to_s), CGI.unescapeHTML(alt)] }
       }],
      ['viewport 允許縮放', Dir["#{ root }/{,posts/*/,about/}index.html"],
       ->(page) { { 'viewport' => [page.text[/<meta\s+name="viewport"[^>]*>/m], Not[/user-scalable/]] } }]
    ],
    '收錄' => [
      ['文章頁沒有 noindex', posts, ->(page) { { 'name="robots"' => [page.text.include?('name="robots"'), false] } }],
      ['sitemap 只列可收錄的頁面', ["#{ root }/sitemap.xml"],
       ->(page) {
         urls = page.text.scan(%r{<loc>([^<]*)</loc>}).flatten
         { '網址數' => [urls.size, 1..], '不該收錄的網址' => [urls.grep(%r{/tags/|/assets/|/google\w+\.html}), []] }
       }],
      ['sitemap 的 tab 頁沒有 lastmod', ["#{ root }/sitemap.xml"],
       ->(page) {
         s = page.text
         { 'tab 頁數' => [listed_tabs.size, 1..], '沒列出的 tab 頁' => [listed_tabs.reject { |tab| s.include?("/#{ tab }/</loc>") }, []],
           '有 lastmod 的 tab 頁' => [listed_tabs.select { |tab| s.match?(%r{/#{ tab }/</loc>\s*<lastmod>}) }, []] }
       }],
      # 題庫網站在另一個 repo，只有繁中，由 seo-hook 加進預設語系的 sitemap
      ['只有預設語系的 sitemap 列出題庫網站，不帶 lastmod', ["#{ root }/sitemap.xml"],
       ->(page) {
         entries = page.text.scan(%r{<url>.*?</url>}m).grep(%r{/gpa-question-webapp/</loc>}).map { |entry| entry.gsub(/\s+/, '') }
         { '題庫網站' => [entries, lang == default_lang ? ["<url><loc>#{ config['url'] }/gpa-question-webapp/</loc></url>"] : []] }
       }],
      # 主題的 feed.xml 直接輸出文章的 author，作者 ID 與名稱不同時會露出 ID
      ['feed 的作者名稱', ["#{ root }/feed.xml"], ->(page) { { '作者' => [page.text.scan(%r{<author>\s*<name>(.*?)</name>}m).flatten.uniq, [byline]] } }]
    ],
    '給 agent 的檔案' => [
      ['llms.txt 列出每篇文章', ["#{ root }/llms.txt"],
       ->(page) { every_post[page.text.scan(%r{\]\(#{ Regexp.escape(local) }/posts/([^/)]+)/index\.md\)}).flatten] }],
      ['articles.json 列出每篇文章', ["#{ root }/articles.json"],
       ->(page) {
         data = articles[page]
         entries = data['posts']
         urls = entries.map { |entry| entry['url'] }
         unordered = entries.each_cons(2).select { |a, b| Time.iso8601(a['date']) < Time.iso8601(b['date']) }
         { 'version' => [data['version'], 1], 'language' => [data['language'], lang], **every_post[urls.filter_map(&article_slug)],
           '不是本語系文章頁的網址' => [urls.reject(&article_slug), []],
           '日期沒有由新到舊' => [unordered.map { |a, b| "#{ article_slug[a['url']] } 排在較新的 #{ article_slug[b['url']] } 前面" }, []] }
       }],
      ['articles.json 與 llms.txt、文章頁相同', ["#{ root }/articles.json"],
       ->(page) {
         llms = check.page("#{ root }/llms.txt")&.text.to_s
         entries = articles[page]['posts']
         differ = entries.flat_map do |entry|
           slug = article_slug[entry['url']] or next []
           line = llms.match(/^- \[(.*)\]\(#{ Regexp.escape("#{ local }/posts/#{ slug }/index.md") }\): (.*) \((\d{4}-\d{2}-\d{2})\)$/)
           next ["#{ slug }: llms.txt 的文章行"] unless line

           image, alt = %w(image image:alt).map { |name| og[check.page("#{ root }/posts/#{ slug }/index.html"), name]&.then { |value| CGI.unescapeHTML(value) } }
           cover = { 'url' => image, 'alt' => alt }.compact if image && image != social_preview
           want = { 'title' => line[1], 'url' => "#{ local }/posts/#{ slug }/", 'date' => line[3], 'description' => (line[2] unless line[2].empty?), 'image' => cover }.compact
           got = entry.merge('date' => entry['date'].to_s[0, 10])
           (want.keys | got.keys).reject { |key| want.key?(key) == got.key?(key) && want[key] == got[key] }.map { |key| "#{ slug }: #{ key }" }
         end
         images = entries.filter_map { |entry| entry.dig('image', 'url') }
         { '與 llms.txt、文章頁不同的欄位' => [differ, []], '不是共用路徑的封面圖' => [images.reject { |url| url.start_with?("#{ origin }/assets/") }, []],
           '不存在的封面圖' => [images.reject { |url| File.file?("#{ site_dir }#{ url.delete_prefix(origin) }") }, []] }
       }],
      ['llms-full.txt 收錄每篇文章的全文', ["#{ root }/llms-full.txt"],
       ->(page) {
         slugs = page.text.scan(%r{^Source: #{ Regexp.escape(local) }/posts/([^/\s]+)/$}).flatten
         missing = post_slugs.reject do |slug|
           markdown = check.page("#{ root }/posts/#{ slug }/index.md")
           markdown && page.text.include?(markdown.text.sub(/\A# .*\n\n/, ''))
         end
         { **every_post[slugs], '全文不符的文章' => [missing, []] }
       }],
      # Cloudflare 把帶 Accept: text/markdown 的請求改寫到這些檔案，少一份 agent 就會拿到 404
      ['文章與「關於」頁有 Markdown 版本', Dir["#{ root }/{posts/*,about}/index.html"].map { |file| file.sub(/html\z/, 'md') },
       ->(page) {
         { '內容' => [page.text, /\S/], 'raw 標籤' => [page.text[/\{% (?:end)?raw %\}/i], nil],
           '程式碼區塊外的 <!DOCTYPE' => [markdown_without_closed_fences(page.text)[/<!DOCTYPE/i], nil] }
       }],
      # 圖片路徑要帶上 media_subpath，否則會指到文章目錄下不存在的檔案
      ['Markdown 版本的圖片都存在', Dir["#{ root }/{posts/*,about}/index.md"],
       ->(page) {
         sources = markdown_without_closed_fences(page.text).scan(/!\[.*?\]\(([^)\s]+)/).flatten.reject { |src| src =~ %r{\A[a-z][a-z0-9+.-]*:}i }
         { '不存在的圖片' => [sources.reject { |src| File.exist?("#{ site_dir }#{ src.delete_prefix(config['baseurl'].to_s) }") }, []] }
       }],
      ['首頁的 Markdown 版本是 llms.txt', ["#{ root }/index.md"], ->(page) { { '與 llms.txt 相同' => [page.text == check.page("#{ root }/llms.txt")&.text, true] } }],
      # 「關於」頁沒寫 title，Jekyll 依檔名補成 About；標題要與 og:title 同樣是主題 locale 的譯名
      ['「關於」頁 Markdown 版本的標題是該語系的譯名', ["#{ root }/about/index.md"],
       ->(page) { { '標題' => [page.text.lines.first.to_s.chomp, "# #{ CGI.unescapeHTML(og[check.page("#{ root }/about/index.html"), 'title'].to_s) }"] } }]
    ]
  }

  rules.each do |group, list|
    summary = list.map do |desc, files, rule|
      check.fail(root, "沒有找到可檢查「#{ desc }」的檔案") if files.empty?
      files.each { |file| check.rule(file, desc, &rule) }
      "#{ desc } #{ files.size }"
    end
    puts "#{ lang } #{ group }: #{ summary.join('、') }"
  end

  # FAQPage JSON-LD（_includes/faq-jsonld.html）。front matter 的 faq 清單是唯一來源，頁面上的「## 常見問題」段落要與它逐字相同：
  # 有 faq 的文章要有一段 FAQPage，題數與每題的問答都等於清單，頁面段落（Markdown 版本）依序含有每一題的問與答；
  # 沒有 faq 的頁面不能輸出 FAQPage，文章也不能只有「常見問題」段落而沒有 faq（兩邊會失去同步）。
  # 頁面段落的題數用「依序逐題都找得到」判斷：問題與答案去掉 Markdown 符號後，要是段落文字的子字串。
  posts_dir = lang == default_lang ? '_posts' : "_posts/#{ lang }"
  faq_plain = ->(text) { text.to_s.gsub(/!?\[([^\]]*)\]\([^)]*\)/, '\1').gsub(/[`*_]/, '').gsub(/\s+/, ' ').strip }
  faq_heading = /^##[ \t]+(?:常見問題|常见问题|FAQ)[ \t]*$/
  faq_expected = []
  Dir[File.expand_path("../#{ posts_dir }/*.md", __dir__)].sort.each do |source|
    slug = File.basename(source, '.md').sub(/\A\d{4}-\d{2}-\d{2}-/, '')
    html_file = "#{ root }/posts/#{ slug }/index.html"
    next unless check.page(html_file)
    text = File.read(source)
    front = text[/\A---\n(.*?)\n---\n/m, 1] or next
    faq = YAML.safe_load(front, permitted_classes: [Date, Time])['faq'] if front.match?(/^faq:/)
    md = check.page(html_file.sub(/html\z/, 'md'))&.text.to_s
    label = "#{ posts_dir }/#{ File.basename(source) }"
    if faq.nil?
      check.fail(label, '有「常見問題」段落但 front matter 沒有 faq 清單') if md.match?(faq_heading)
      next
    end
    unless faq.is_a?(Array) && faq.any? && faq.all? { |q| q.is_a?(Hash) && q.keys.sort == %w(answer question) && q.values.all? { |v| v.is_a?(String) && !v.strip.empty? } }
      check.fail(label, 'faq 要是非空清單，每項只有非空字串的 question 與 answer')
      next
    end
    faq_expected << html_file
    check.rule(html_file, "FAQPage JSON-LD 要剛好一段，題數與問答等於 #{ label } 的 faq 清單") do |page|
      lds = page.json_ld.select { |d| d['@type'] == 'FAQPage' }
      entities = lds.size == 1 ? lds[0]['mainEntity'] || [] : []
      # 題數不同時只報題數，逐題比對只會重複同一件事
      questions = entities.size != faq.size ? {} : entities.zip(faq).each_with_index.to_h do |(e, q), i|
        ["第 #{ i + 1 } 題", [[e['@type'], e['name'], e.dig('acceptedAnswer', '@type'), e.dig('acceptedAnswer', 'text')], ['Question', q['question'], 'Answer', q['answer']]]]
      end
      { '段數' => [lds.size, 1], '@context' => [lds.first&.fetch('@context', nil), 'https://schema.org'], '題數' => [entities.size, faq.size], **questions }
    end
    section = md[/#{ faq_heading.source }\n(.*?)(?=^##[ \t]|\z)/m, 1]
    pos = 0
    visible = faq_plain[section]
    missing = section.nil? ? '「## 常見問題」段落' : faq.flat_map { |q| [q['question'], q['answer']] }.find do |part|
      found = visible.index(faq_plain[part], pos)
      pos = found + faq_plain[part].size if found
      !found
    end
    check.fail(label, "頁面「## 常見問題」段落要依序含有 faq 清單每一題的問題與答案 找不到 #{ missing.inspect }") if missing
  end
  other_roots = (config['languages'] - [lang]).map { |other| "#{ site_dir }/#{ other }/" }
  Dir["#{ root }/**/index.html"].sort.reject { |file| other_roots.any? { |dir| file.start_with?(dir) } }.each do |file|
    next if faq_expected.include?(file)

    check.fail(file, '沒有 faq 清單的頁面輸出了 FAQPage JSON-LD') if check.page(file).text.include?('"@type":"FAQPage"')
  end
  puts "#{ lang }: FAQPage JSON-LD #{ faq_expected.size }"
end

check.finish
