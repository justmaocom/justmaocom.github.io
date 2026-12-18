#!/usr/bin/env ruby
# bundle exec ruby tools/test-doc-links.rb。所有測試資料都放在暫存 git repo。
require 'fileutils'
require 'open3'
require 'tmpdir'

Encoding.default_external = 'UTF-8'

def check(*expected)
  _, errors, status = Open3.capture3(RbConfig.ruby, File.join(__dir__, 'check-doc-links.rb'))
  if expected.empty?
    abort errors unless status.success?
    return
  end
  abort "錯誤的連結通過了檢查：#{expected}" if status.success?
  expected.each do |message|
    abort "沒有回報 #{message}\n#{errors}" unless errors.include?(message)
  end
end

Dir.mktmpdir do |root|
  Dir.chdir(root) do
    system('git', 'init', '-q', exception: true)
    FileUtils.mkdir_p(%w[docs tools _posts])
    File.write('tools/run.sh', '')
    File.write('docs/cover.webp', '')
    File.write('_posts/post.md', "[站內](../missing.md)\n")
    File.write('docs/seo.md', "# SEO\n\n## 逐頁檢查\n")
    File.write('docs/layout.md', <<~DOC)
      # 版面

      見[逐頁檢查](seo.md#逐頁檢查)、[本頁](#版面)、[工具](../tools/run.sh)、[目錄](../tools/)、[網站](/blog/)。

      [編碼](seo.md#%E9%80%90%E9%A0%81%E6%AA%A2%E6%9F%A5)、[原始碼](seo.md?plain=1#逐頁檢查)、[本頁原始碼](?plain=1)、[頂端](seo.md#)、[根目錄](../)、
      [外部](https://example.com/missing.md)、<a href="seo.md#逐頁檢查">HTML</a>、![圖](cover.webp)、<img src="cover.webp">

      `[行內](missing.md)`

      ```markdown
      [範例](missing.md)
      ```
    DOC
    system('git', 'add', '.', exception: true)
    check

    File.write('docs/layout.md', File.read('docs/layout.md').sub('#逐頁檢查', '#舊標題').sub('run.sh', 'gone.sh'))
    File.write('docs/draft.md', '')
    File.write('docs/seo.md', "#{File.read('docs/seo.md')}\n[草稿](draft.md)、![圖](../gone.png)、<a href=\"gone.md\">HTML</a>、<img src=\"gone.webp\">、[壞](50%.md)\n")
    check('docs/layout.md:3: seo.md#舊標題 在 docs/seo.md 找不到標題錨點 #舊標題',
          'docs/layout.md:3: ../tools/gone.sh 指向 git 沒有追蹤的檔案 tools/gone.sh',
          'docs/seo.md:5: draft.md 指向 git 沒有追蹤的檔案 docs/draft.md',
          'docs/seo.md:5: ../gone.png 指向 git 沒有追蹤的檔案 gone.png',
          'docs/seo.md:5: gone.md 指向 git 沒有追蹤的檔案 docs/gone.md',
          'docs/seo.md:5: gone.webp 指向 git 沒有追蹤的檔案 docs/gone.webp',
          'docs/seo.md:5: 50%.md 的百分比編碼無效')
  end
end

puts '文件連結檢查的回歸測試通過'
