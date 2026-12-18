#!/usr/bin/env ruby
# 先建置網站，再跑 ruby tools/test-page-metadata.rb [site_dir]。只改暫存副本。
require 'fileutils'
require 'open3'
require 'tmpdir'

def mutate(file, pattern)
  html = File.read(file)
  changed = html.sub(pattern) { |match| yield match }
  abort "#{file}: 找不到可修改的欄位 #{pattern}" if changed == html
  File.write(file, changed)
end

def expect_failure(script, root, expected)
  _, errors, status = Open3.capture3(RbConfig.ruby, File.join(__dir__, script), root)
  abort "#{script}: 錯誤的成品通過了檢查" if status.success?
  expected.each do |path, field|
    message = "#{root}/#{path}: #{field}"
    abort "#{script}: 沒有回報 #{message}\n#{errors}" unless errors.include?(message)
  end
end

Dir.mktmpdir do |root|
  FileUtils.cp_r("#{ARGV.fetch(0, '_site')}/.", root)
  # 同一語系一篇少一個、一篇多一個，總數不變，兩個檔案都要被點名。
  missing, duplicate = Dir.glob('en/posts/*/index.html', base: root).first(2)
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

  common = [[missing, 'og:url 應有 1 個，實際 0 個'], [duplicate, 'og:url 應有 1 個，實際 2 個'],
            [redirect, 'canonical'], [redirect, 'refresh'], ['en/newsletter/index.html', 'og:url']]
  expect_failure('check-seo.rb', root, common)
  expect_failure('check-i18n.rb', root, common + [
    ['index.html', 'search.json 路徑'], ['en/blog/page2/index.html', 'search.json 路徑'],
    ['zh-CN/newsletter/index.html', '電子報表單']
  ])
end

puts '逐頁檢查的回歸測試通過'
