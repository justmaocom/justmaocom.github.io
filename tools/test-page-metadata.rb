#!/usr/bin/env ruby
# 先建置網站，再跑 ruby tools/test-page-metadata.rb [site_dir]。只改暫存副本。
require 'fileutils'
require 'json'
require 'open3'
require 'tmpdir'
require 'yaml'

def mutate(file, pattern)
  html = File.read(file)
  changed = html.sub(pattern) { |match| yield match }
  abort "#{file}: 找不到可修改的欄位 #{pattern}" if changed == html
  File.write(file, changed)
end

def mutate_articles(file)
  data = JSON.parse(File.read(file))
  yield data.fetch('posts')
  File.write(file, JSON.pretty_generate(data))
end

def expect_failure(script, root, expected)
  _, errors, status = Open3.capture3(RbConfig.ruby, File.join(__dir__, script), root)
  abort "#{script}: 錯誤的成品通過了檢查" if status.success?
  expected.each do |path, field|
    message = /#{Regexp.escape("#{root}/#{path}: ")}#{field.is_a?(Regexp) ? field : Regexp.escape(field)}/
    abort "#{script}: 沒有回報 #{message.source}\n#{errors}" unless errors.match?(message)
  end
end

origin = YAML.load_file(File.expand_path('../_config.yml', __dir__)).fetch('url')

Dir.mktmpdir do |root|
  FileUtils.cp_r("#{ARGV.fetch(0, '_site')}/.", root)
  # 同一語系一篇少一個、一篇多一個，總數不變，兩個檔案都要被點名。
  missing, duplicate, retyped = Dir.glob('en/posts/*/index.html', base: root).first(3)
  tag = /<meta property="og:url"[^>]*>/
  mutate("#{root}/#{missing}", tag) { '' }
  mutate("#{root}/#{duplicate}", tag) { |s| s * 2 }
  # 兩個標籤都指到存在的第 3 頁，只有對照原路徑才知道頁碼不對。
  redirect = 'zh-CN/page2/index.html'
  mutate("#{root}/#{redirect}", /<head>.*?<\/head>/m) { |s| s.gsub('/blog/page2/', '/blog/page3/') }
  mutate("#{root}/en/newsletter/index.html", /<meta property="og:url"[^>]*>/) { |s| s.sub('/en/', '/') }
  mutate("#{root}/index.html", /data-index="[^"]*"/) { '' }
  mutate("#{root}/en/blog/page2/index.html", /data-index="[^"]*"/) { '' }
  mutate("#{root}/zh-CN/newsletter/index.html", /<form\b.*?<\/form>/m) { '' }
  # 欄位不符要印出預期與實際值，解析失敗要帶上原因，缺檔要指出是哪條規則要讀它。
  mutate("#{root}/#{retyped}", /<meta property="og:type" content="article"/) { '<meta property="og:type" content="website"' }
  broken = Dir.glob('zh-CN/posts/*/index.html', base: root).first
  mutate("#{root}/#{broken}", %r{<script type="application/ld\+json">\{}) { |s| "#{s}," }
  mutate("#{root}/zh-CN/index.html", /data-request-options="\{/) { 'data-request-options="{,' }
  File.delete("#{root}/zh-CN/llms.txt")
  # 長的值只差在結尾時，訊息也要印出不同的地方，不能兩邊都截在同一段開頭。
  faq = Dir.glob("en/posts/*/index.html", base: root).find { |file| File.read("#{root}/#{file}").include?(%q{"@type":"FAQPage"}) }
  mutate("#{root}/#{faq}", /"acceptedAnswer":{"@type":"Answer","text":"[^"]*"/) { |s| s.sub(/"\z/, %q{ TAIL-EDIT"}) }
  slug = ->(entry) { entry['url'][%r{/posts/([^/]+)/\z}, 1] }
  dropped = repeated = unprefixed = oldest = prefixed = coverless = nil
  mutate_articles("#{root}/en/articles.json") do |posts|
    dropped, repeated, unprefixed, oldest = [2, 3, 4, -1].map { |i| slug[posts[i]] }
    posts[2] = posts[3]
    posts[4]['url'] = posts[4]['url'].sub("#{origin}/en/", "#{origin}/")
    posts[0], posts[-1] = posts[-1], posts[0]
  end
  mutate_articles("#{root}/articles.json") do |posts|
    prefixed = posts[1]['image']['url'].sub("#{origin}/", "#{origin}/en/")
    posts[1]['image']['url'] = prefixed
    coverless = slug[posts[2]]
    posts[2].delete('image')
  end

  url_mismatch = %(og:url 預期 "#{origin}/en/newsletter/"，實際 "#{origin}/newsletter/")
  common = [[missing, 'og:url 應有 1 個，實際 0 個'], [duplicate, 'og:url 應有 1 個，實際 2 個'],
            [redirect, %(canonical 預期 "#{origin}/zh-CN/blog/page2/"，實際 "#{origin}/zh-CN/blog/page3/")],
            [redirect, 'refresh'], ['en/newsletter/index.html', url_mismatch]]
  expect_failure('check-seo.rb', root, common + [
    [retyped, 'og:type 預期 "article"，實際 "website"'], [broken, '文章 JSON-LD 的 author JSON::ParserError'],
    ['zh-CN/llms.txt', 'llms.txt 列出每篇文章 缺少檔案'], [faq, /FAQPage JSON-LD .* 第 1 題 預期 .*，實際 .*TAIL-EDIT/],
    ['en/articles.json', /articles\.json 列出每篇文章 缺少的文章 預期 \[\]，實際 .*"#{dropped}"/],
    ['en/articles.json', %(articles.json 列出每篇文章 重複的文章 預期 []，實際 ["#{repeated}"])],
    ['en/articles.json', /articles\.json 列出每篇文章 不是本語系文章頁的網址 預期 \[\]，實際 \["#{Regexp.escape(origin)}\/posts\/#{unprefixed}\/"\]/],
    ['en/articles.json', /articles\.json 列出每篇文章 日期沒有由新到舊 預期 \[\]，實際 \["#{oldest} 排在較新的 /],
    ['articles.json', %(articles.json 與 llms.txt、文章頁相同 不是共用路徑的封面圖 預期 []，實際 ["#{prefixed}"])],
    ['articles.json', /articles\.json 與 llms\.txt、文章頁相同 與 llms\.txt、文章頁不同的欄位 預期 \[\]，實際 .*"#{coverless}: image"/]
  ])
  expect_failure('check-i18n.rb', root, common + [
    ['index.html', 'search.json 路徑'], ['en/blog/page2/index.html', 'search.json 路徑'],
    ['zh-CN/newsletter/index.html', '電子報表單'], [broken, 'JSON-LD JSON::ParserError'],
    ['zh-CN/index.html', 'AI 搜尋的文章範圍 JSON::ParserError'], ['zh-CN', '沒有找到任何 llms.txt'],
    ['en/articles.json', %(articles.json 預期 以 "#{origin}/en/" 或 "#{origin}/assets/" 開頭，實際 "#{origin}/posts/#{unprefixed}/")]
  ])
end

puts '逐頁檢查的回歸測試通過'
