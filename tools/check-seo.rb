#!/usr/bin/env ruby
#
# 檢查建置成品的 SEO 輸出：作者與署名連結、文章與首頁的結構化資料、標題後綴、tab 頁的結構化資料、標籤頁 noindex、
# sitemap 內容、x-default 與 feed 連結、封面圖的載入方式、alt 與授權資訊、viewport、首頁的內容、
# 首頁、文章列表（/blog/）與分類頁的標題與描述、首頁資料指到的文章有沒有三語版本、
# llms.txt 的文章清單、llms-full.txt 的文章全文、給 agent 的 Markdown 版本、其中的圖片路徑與「關於」頁的標題、文章的 BreadcrumbList、
# 有 front matter faq 清單的文章的 FAQPage JSON-LD、404 頁的版型。
#
# _plugins/seo-hook.rb 與 _includes/metadata-hook.html 依賴主題和 jekyll-seo-tag 的輸出格式，
# 格式一變就會靜默失效，所以這裡只看成品。語系網址的檢查在 tools/check-i18n.rb。
#
# Usage: ruby tools/check-seo.rb [site_dir]
#   site_dir 是 _site 加上 baseurl，預設 _site

require 'bundler/setup'
require 'cgi'
require 'json'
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
failures = []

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
    failures << "_data/home.yml: #{ dir } 沒有 #{ slug } 這篇文章" if Dir[File.expand_path("../#{ dir }/[0-9]*-[0-9]*-[0-9]*-#{ slug }.md", __dir__)].none? { |file| File.basename(file) =~ /\A\d{4}-\d{2}-\d{2}-#{ Regexp.escape(slug) }\.md\z/ }
  end
end

config['languages'].each do |lang|
  root = lang == default_lang ? site_dir : "#{ site_dir }/#{ lang }"
  prefix = lang == default_lang ? '' : "/#{ lang }"
  suffix = config['title_suffix']
  site_title = config.dig('i18n_site', lang, 'title') || config['title']
  home_title = config.dig('i18n_site', lang, 'home_title') || config['home_title']
  title = ->(html) { CGI.unescapeHTML(html[%r{<title>(.*?)</title>}m, 1]) }
  description = ->(html) { html[/<meta name="description" content="([^"]*)"/, 1] }
  home_description = (description[File.read("#{ root }/index.html")] rescue nil)
  json_ld = ->(html) { JSON.parse(html[%r{<script type="application/ld\+json">(.*?)</script>}m, 1]) }
  breadcrumbs = ->(html) { html.scan(%r{<script type="application/ld\+json">(.*?)</script>}m).map { |(json)| JSON.parse(json) }.select { |d| d['@type'] == 'BreadcrumbList' } }
  SitePage.each(root, lang, config, failures, head_only: true) do |page|
    head = page.head
    page.check('title', head.css('title')) { |n| !n.text.strip.empty? }
    %w[author description viewport].each do |name|
      page.check(name, head.css(%(meta[name="#{name}"]))) { |n| !n['content'].to_s.strip.empty? }
    end
    %w[og:title og:description og:image].each do |name|
      page.check(name, head.css(%(meta[property="#{name}"]))) { |n| !n['content'].to_s.strip.empty? }
    end
    page.check('og:type', head.css('meta[property="og:type"]')) do |n|
      n['content'] == (page.post? ? 'article' : 'website')
    end
    page.check('article:published_time', head.css('meta[property="article:published_time"]'), page.post? ? 1 : 0) do |n|
      !n['content'].to_s.strip.empty?
    end
    page.check('feed 連結', head.css('link[rel="alternate"][type="application/atom+xml"]')) do |n|
      n['href'] == "#{config['baseurl']}#{prefix}/feed.xml"
    end
    # 分類名稱不一定能跨語系配對，分類索引 /categories/ 仍有對應頁。
    category = page.path.match?(%r{\A/categories/[^/]+/\z})
    (config['languages'] + ['x-default']).each do |code|
      target = code == 'x-default' ? 'en' : code
      target_prefix = target == default_lang ? '' : "/#{target}"
      page.check("hreflang #{code}", head.css(%(link[rel="alternate"][hreflang="#{code}"])), category ? 0 : 1) do |n|
        URI.decode_uri_component(n['href'].to_s) == "#{origin}#{target_prefix}#{page.path}"
      end
    end
    if page.path.start_with?('/tags/')
      page.check('robots', head.css('meta[name="robots"]')) { |n| n['content'] == 'noindex, follow' }
    end
  end

  # [說明, 檔案, 檔案內容應滿足的條件]
  checks = [
    ['文章 JSON-LD 的 author', Dir["#{ root }/posts/*/index.html"],
     ->(s) { json_ld[s].then { |d| d['@type'] == 'BlogPosting' && d.dig('author', 'name') == config.dig('author', 'name') } }],
    ['文章 JSON-LD 的語言與發行者', Dir["#{ root }/posts/*/index.html"],
     ->(s) { json_ld[s].then { |d| d['inLanguage'] == lang && d['publisher'] && d['publisher'] == d['author'] } }],
    # 署名原本連到 social.links 的第一個（X）；文章改由 _data/authors.yml 指定作者後連到「關於」頁
    ['文章署名連到「關於」頁', Dir["#{ root }/posts/*/index.html"],
     ->(s) { s.include?(%(<a href="#{ origin }#{ prefix }/about/">#{ config.dig('social', 'name') }</a>)) }],
    # 主題的 feed.xml 直接輸出文章的 author，作者 ID 與名稱不同時會露出 ID
    ['feed 的作者名稱', ["#{ root }/feed.xml"],
     ->(s) { s.scan(%r{<author>\s*<name>(.*?)</name>}m).flatten.then { |names| names.any? && names.uniq == [config.dig('social', 'name')] } }],
    # 英文版在 i18n_site 把 alternate_name 留空，不輸出
    ['首頁 WebSite 的 alternateName', ["#{ root }/index.html"],
     ->(s) { json_ld[s].then { |d| d['@type'] == 'WebSite' && d['alternateName'] == config.dig('i18n_site', lang).to_h.fetch('alternate_name', config['alternate_name']) } }],
    ['<title> 後綴', Dir["#{ root }/{posts/*,about,archives}/index.html"],
     ->(s) { s[%r{<title>(.*?)</title>}m, 1].then { |t| t.end_with?(" | #{ suffix }") && (site_title == suffix || !t.end_with?(" | #{ site_title }")) } }],
    ['tab 頁不是文章', tabs.map { |tab| "#{ root }/#{ tab }/index.html" },
     ->(s) { json_ld[s].then { |d| d['@type'] != 'BlogPosting' && !d.key?('datePublished') } }],
    ['文章頁沒有 noindex', Dir["#{ root }/posts/*/index.html"], ->(s) { !s.include?('name="robots"') }],
    ['sitemap 只列可收錄的頁面', ["#{ root }/sitemap.xml"],
     ->(s) { s.scan(%r{<loc>([^<]*)</loc>}).flatten.then { |urls| urls.any? && urls.none? { |u| u =~ %r{/tags/|/assets/|/google\w+\.html} } } }],
    ['「關於」頁是 ProfilePage', ["#{ root }/about/index.html"],
     ->(s) { json_ld[s].then { |d| d['@type'] == 'ProfilePage' && d.dig('mainEntity', 'name') == config.dig('social', 'name') && d['description'] && d.dig('mainEntity', 'description') == d['description'] } }],
    ['JSON-LD 圖片型別', Dir["#{ root }/posts/*/index.html"], ->(s) { !s.include?('"imageObject"') }],
    # Google 圖片要 contentUrl 加 license 才會顯示授權資訊；授權與頁尾的 CC BY 4.0 標示一致。
    # acquireLicensePage 要等於本頁網址，語系前綴由 check-i18n 的「JSON-LD url」把關
    ['封面圖的授權資訊', Dir["#{ root }/posts/*/index.html"],
     ->(s) {
       d = json_ld[s]
       image = d['image']
       image.nil? || (image['contentUrl'] == image['url'] && image['license'] == 'https://creativecommons.org/licenses/by/4.0/' &&
                      image['creator'] == d['author'] && image['creditText'] == d.dig('author', 'name') && s.include?(%(href="#{ image['license'] }")) &&
                      image['copyrightNotice'] == "© #{ d['datePublished'][0, 4] } #{ d.dig('author', 'name') }" && image['acquireLicensePage'] == d['url'])
     }],
    ['sitemap 的 tab 頁沒有 lastmod', ["#{ root }/sitemap.xml"],
     ->(s) { listed_tabs.any? && listed_tabs.all? { |tab| s.include?("/#{ tab }/</loc>") && s !~ %r{/#{ tab }/</loc>\s*<lastmod>} } }],
    ['首頁標題', ["#{ root }/index.html"], ->(s) { title[s] == home_title }],
    # 首頁是 landing：一個 h1、一份訂閱表單、沒有文章卡片；_data/home.yml 缺字串或 slug 寫錯時會留下空的標題、段落或連結
    ['首頁是 landing', ["#{ root }/index.html"],
     ->(s) {
       landing = s[%r{<div class="home-landing">.*?</main>}m]
       # 搜尋結果的 :count 由 post-search.js 在輸入後代入，其他位置仍需在建置時填好
       landing = landing&.sub(/ data-results="[^"]*"/, '')
       landing && landing.scan(/id="post-search-input"/).size == 1 &&
         s.scan(/<h1[\s>]/).size == 1 && s.scan(/<form[\s>]/).size == 1 && !s.include?('class="card-title') &&
         landing !~ %r{<(h[1-3]|p|li|a|time|span)\b[^>]*>\s*</\1>} && landing !~ /:count|:name/
     }],
    ['文章列表有自己的標題與描述', ["#{ root }/blog/index.html"],
     ->(s) {
       title[s] != home_title && title[s].end_with?(" | #{ suffix }") && description[s] && description[s] != home_description &&
         s[/property="og:description" content="([^"]*)"/, 1] == description[s]
     }],
    ['文章列表分頁的標題帶頁碼', Dir["#{ root }/blog/page*/index.html"],
     ->(s) { title[s] != home_title && title[s] =~ /\d/ && title[s].end_with?(" | #{ suffix }") }],
    # 分頁原本沿用站台描述。頁碼要出現在描述裡，og:description 也要同一句，不能只改 <title>
    ['文章列表分頁有自己的描述', Dir["#{ root }/blog/page*/index.html"],
     ->(s) {
       num = s[%r{rel="canonical" href="[^"]*/page(\d+)/"}, 1]
       text = description[s]
       text && num && text != home_description && text.include?(num) && !text.include?(':num') &&
         s[/property="og:description" content="([^"]*)"/, 1] == text
     }],
    # 整頁唯一的 h1 是頁面標題，後面要有那一行說明（缺字串或 :count 沒換掉都算失敗）
    ['文章列表只有一個 h1，卡片標題不是 h1', Dir["#{ root }/blog/{,page*/}index.html"],
     ->(s) { s.scan(/<h1[\s>]/).size == 1 && s =~ %r{<h1 class="dynamic-title">[^<]*\S[^<]*</h1>\s*<p>[^<:]*\d[^<:]*</p>} && s.include?('class="card-title') && !s.include?('<h1 class="card-title') }],
    ['置頂標籤有文字', Dir["#{ root }/blog/{,page*/}index.html"],
     ->(s) { s.scan(%r{<div class="pin[ "].*?<span>(.*?)</span>}m).flatten.all? { |text| !text.strip.empty? } }],
    ['分頁連結帶尾斜線', Dir["#{ root }/blog/{,page*/}index.html"],
     ->(s) { s.scan(%r{href="[^"]*/page\d+/?"}).then { |links| links.any? && links.all? { |link| link.end_with?('/"') } } }],
    # 主題的 post-paginator.html 把第 1 頁寫死成 /，本站覆寫成文章列表
    ['分頁的第 1 頁連到文章列表', Dir["#{ root }/blog/page*/index.html"],
     ->(s) { s.scan(/class="page-link" href="([^"]*)"/).flatten.then { |links| links.include?("#{ config['baseurl'] }#{ prefix }/blog/") && !links.include?("#{ config['baseurl'] }#{ prefix }/") } }],
    # 標題不能只是「分類名稱 | 後綴」，描述不能沿用站台描述
    ['分類頁有自己的標題與描述', Dir["#{ root }/categories/*/index.html"],
     ->(s) { title[s] != "#{ CGI.unescapeHTML(s[/property="og:title" content="([^"]*)"/, 1]) } | #{ suffix }" && description[s] && description[s] != home_description }],
    ['「彙整」與「分類」頁有自己的描述', %w(archives categories).map { |tab| "#{ root }/#{ tab }/index.html" },
     ->(s) { description[s] && description[s] != home_description && description[s] !~ /:count/ }],
    # 標題不能只是「專案 | 後綴」，描述不能是內文開頭的泛稱
    ['「專案」頁有自己的標題與描述', ["#{ root }/projects/index.html"],
     ->(s) { title[s] != "#{ CGI.unescapeHTML(s[/property="og:title" content="([^"]*)"/, 1]) } | #{ suffix }" && title[s].end_with?(" | #{ suffix }") && description[s] && description[s] != home_description && !description[s].start_with?('These are projects', '這裡收錄', '这里收录') }],
    # 主題的 404 頁不在導覽分頁的 collection 裡，改版時被漏掉過。gem 的 <p class="lead"> 要換成一般段落才會進標題區
    ['404 頁沿用導覽分頁的版型', ["#{ root }/404.html"],
     ->(s) { s.include?('class="index-nav"') && s.match?(%r{<header class="index-hero"><div><h1>[^<]*\S[^<]*</h1><p>[^<]*\S[^<]*</p></div>}) }],
    # 沒有封面的文章不會有 preview-img；有的話第一張要立即載入，其餘維持 lazy
    ['第一張封面圖優先載入', Dir["#{ root }/{blog/,posts/*/}index.html"],
     ->(s) { s[/class="[^"]*\bpreview-img\b[^>]*>\s*<img\b[^>]*>/].then { |cover| cover ? cover.include?('fetchpriority="high"') && cover !~ /shimmer|loading="lazy"/ : !s.include?('preview-img') } }],
    # 主題處理 <img> 時曾把 alt 裡的「 /」刪掉；og:image:alt 由 seo-tag 輸出，不經過那段，拿來對照
    ['封面圖的 alt 與 og:image:alt 相同', Dir["#{ root }/posts/*/index.html"],
     ->(s) { s[/property="og:image:alt" content="([^"]*)"/, 1].then { |alt| alt.nil? || CGI.unescapeHTML(s[/\bpreview-img\b[^>]*>\s*<img\b[^>]*?\balt="([^"]*)"/, 1].to_s) == CGI.unescapeHTML(alt) } }],
    ['viewport 允許縮放', Dir["#{ root }/{,posts/*/,about/}index.html"],
     ->(s) { s[/<meta\s+name="viewport"[^>]*>/m].then { |tag| tag && !tag.include?('user-scalable') } }],
    ['llms.txt 列出每篇文章', ["#{ root }/llms.txt"],
     ->(s) { s.scan(%r{\]\(#{ Regexp.escape("#{ origin }#{ prefix }") }/posts/([^/)]+)/index\.md\)}).flatten.sort.then { |slugs| slugs.any? && slugs == Dir["#{ root }/posts/*/index.html"].map { |file| File.basename(File.dirname(file)) }.sort } }],
    ['llms-full.txt 收錄每篇文章的全文', ["#{ root }/llms-full.txt"],
     ->(s) {
       dirs = Dir["#{ root }/posts/*/index.html"].map { |file| File.dirname(file) }
       s.scan(%r{^Source: #{ Regexp.escape("#{ origin }#{ prefix }") }/posts/([^/\s]+)/$}).flatten.sort.then { |slugs| slugs.any? && slugs == dirs.map { |dir| File.basename(dir) }.sort } &&
         dirs.all? { |dir| s.include?(File.read("#{ dir }/index.md").sub(/\A# .*\n\n/, '')) }
     }],
    # Cloudflare 把帶 Accept: text/markdown 的請求改寫到這些檔案，少一份 agent 就會拿到 404
    ['文章與「關於」頁有 Markdown 版本', Dir["#{ root }/{posts/*,about}/index.html"].map { |file| file.sub(/html\z/, 'md') },
     ->(s) { !s.strip.empty? && s !~ /\{% (?:end)?raw %\}/i && markdown_without_closed_fences(s) !~ /<!DOCTYPE/i }],
    # 圖片路徑要帶上 media_subpath，否則會指到文章目錄下不存在的檔案
    ['Markdown 版本的圖片都存在', Dir["#{ root }/{posts/*,about}/index.md"],
     ->(s) { markdown_without_closed_fences(s).scan(/!\[.*?\]\(([^)\s]+)/).flatten.reject { |src| src =~ %r{\A[a-z][a-z0-9+.-]*:}i }.all? { |src| File.exist?("#{ site_dir }#{ src.delete_prefix(config['baseurl'].to_s) }") } }],
    ['首頁的 Markdown 版本是 llms.txt', ["#{ root }/index.md"], ->(s) { s == File.read("#{ root }/llms.txt") }],
    # 「關於」頁沒寫 title，Jekyll 依檔名補成 About；標題要與 og:title 同樣是主題 locale 的譯名
    ['「關於」頁 Markdown 版本的標題是該語系的譯名', ["#{ root }/about/index.md"],
     ->(s) { s.lines.first.to_s.chomp == "# #{ CGI.unescapeHTML(File.read("#{ root }/about/index.html")[/property="og:title" content="([^"]*)"/, 1].to_s) }" }],
    # 首頁 → 分類 → 文章。分類網址要與頁面上的分類連結相同、指向已建置的分類頁；
    # 最後一項沒有 item，名稱與 <title> 相同（seo-tag 的 headline 會把 ' 換成 ’，不能拿來比）
    ['文章的 BreadcrumbList', Dir["#{ root }/posts/*/index.html"],
     ->(s) {
       items = breadcrumbs[s].then { |lists| lists.size == 1 ? lists[0]['itemListElement'] : [] }
       categories = items[1...-1].to_a
       # 只看文章頁首 .post-path 的分類連結，內文也可能連到分類頁
       links = s[%r{class="post-path">.*?</nav>}m].to_s.scan(%r{href="(#{ config['baseurl'] }#{ prefix }/categories/[^"]+)"}).flatten.map { |href| "#{ config['url'] }#{ href }" }
       items.size >= 2 && items.map { |i| i['position'] } == (1..items.size).to_a &&
         items[0]['item'] == "#{ origin }#{ prefix }/" && categories.map { |i| i['item'] } == links &&
         categories.all? { |i| File.exist?("#{ root }#{ URI.decode_uri_component(i['item'].delete_prefix("#{ origin }#{ prefix }")) }index.html") } &&
         !items[-1].key?('item') && items[-1]['name'] == title[s].delete_suffix(" | #{ suffix }")
     }]
  ]

  summary = checks.map do |desc, files, valid|
    failures << "#{ root }: 沒有找到可檢查「#{ desc }」的檔案" if files.empty?
    files.each do |file|
      ok = File.exist?(file) && (valid[File.read(file)] rescue false)
      failures << "#{ file }: #{ desc }" unless ok
    end
    "#{ desc } #{ files.size }"
  end
  puts "#{ lang }: #{ summary.join('、') }"

  # FAQPage JSON-LD（_includes/faq-jsonld.html）。front matter 的 faq 清單是唯一來源，頁面上的「## 常見問題」段落要與它逐字相同：
  # 有 faq 的文章要有一段 FAQPage，題數與每題的問答都等於清單，頁面段落（Markdown 版本）依序含有每一題的問與答；
  # 沒有 faq 的頁面不能輸出 FAQPage，文章也不能只有「常見問題」段落而沒有 faq（兩邊會失去同步）。
  # 頁面段落的題數用「依序逐題都找得到」判斷：問題與答案去掉 Markdown 符號後，要是段落文字的子字串。
  posts_dir = lang == default_lang ? '_posts' : "_posts/#{ lang }"
  faq_ld = ->(html) { html.scan(%r{<script type="application/ld\+json">(.*?)<\/script>}m).map { |(json)| JSON.parse(json) }.select { |d| d['@type'] == 'FAQPage' } }
  faq_plain = ->(text) { text.to_s.gsub(/!?\[([^\]]*)\]\([^)]*\)/, '\1').gsub(/[`*_]/, '').gsub(/\s+/, ' ').strip }
  faq_heading = /^##[ \t]+(?:常見問題|常见问题|FAQ)[ \t]*$/
  faq_expected = []
  Dir[File.expand_path("../#{ posts_dir }/*.md", __dir__)].sort.each do |source|
    slug = File.basename(source, '.md').sub(/\A\d{4}-\d{2}-\d{2}-/, '')
    html_file = "#{ root }/posts/#{ slug }/index.html"
    next unless File.exist?(html_file)
    text = File.read(source)
    front = text[/\A---\n(.*?)\n---\n/m, 1] or next
    faq = YAML.safe_load(front, permitted_classes: [Date, Time])['faq'] if front.match?(/^faq:/)
    md = File.read(html_file.sub(/html\z/, 'md'))
    html = File.read(html_file)
    label = "#{ posts_dir }/#{ File.basename(source) }"
    if faq.nil?
      failures << "#{ label }: 有「常見問題」段落但 front matter 沒有 faq 清單" if md.match?(faq_heading)
      next
    end
    unless faq.is_a?(Array) && faq.any? && faq.all? { |q| q.is_a?(Hash) && q.keys.sort == %w(answer question) && q.values.all? { |v| v.is_a?(String) && !v.strip.empty? } }
      failures << "#{ label }: faq 要是非空清單，每項只有非空字串的 question 與 answer"
      next
    end
    faq_expected << html_file
    lds = faq_ld[html]
    entities = lds.size == 1 ? lds[0]['mainEntity'] : []
    unless lds.size == 1 && lds[0]['@context'] == 'https://schema.org' && entities.size == faq.size &&
           entities.zip(faq).all? { |e, q| e['@type'] == 'Question' && e['name'] == q['question'] && e.dig('acceptedAnswer', '@type') == 'Answer' && e.dig('acceptedAnswer', 'text') == q['answer'] }
      failures << "#{ html_file }: FAQPage JSON-LD 要剛好一段，題數與問答等於 #{ label } 的 faq 清單"
    end
    section = md[/#{ faq_heading.source }\n(.*?)(?=^##[ \t]|\z)/m, 1]
    pos = 0
    visible = faq_plain[section]
    in_order = !section.nil? && faq.all? do |q|
      [q['question'], q['answer']].all? do |part|
        found = visible.index(faq_plain[part], pos)
        pos = found + faq_plain[part].size if found
        found
      end
    end
    failures << "#{ label }: 頁面「## 常見問題」段落要依序含有 faq 清單每一題的問題與答案" unless in_order
  end
  other_roots = (config['languages'] - [lang]).map { |other| "#{ site_dir }/#{ other }/" }
  Dir["#{ root }/**/index.html"].sort.reject { |file| other_roots.any? { |dir| file.start_with?(dir) } }.each do |file|
    failures << "#{ file }: 沒有 faq 清單的頁面輸出了 FAQPage JSON-LD" if !faq_expected.include?(file) && File.read(file).include?('"@type":"FAQPage"')
  end
  puts "#{ lang }: FAQPage JSON-LD #{ faq_expected.size }"
end

abort failures.join("\n") unless failures.empty?
