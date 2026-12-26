#!/usr/bin/env ruby
# ruby tools/test-content.rb。所有測試資料都放在暫存目錄。
require 'fileutils'
require 'open3'
require 'tmpdir'
require 'yaml'

def check(*expected)
  _, errors, status = Open3.capture3(RbConfig.ruby, File.join(__dir__, 'check-content.rb'))
  if expected.empty?
    abort errors unless status.success?
    return
  end
  abort "錯誤的來源通過了檢查：#{expected}" if status.success?
  expected.each do |message|
    abort "沒有回報 #{message}\n#{errors}" unless errors.include?(message)
  end
end

Dir.mktmpdir do |root|
  Dir.chdir(root) do
    File.write('_config.yml', "languages: [en, zh-TW, zh-CN]\ndefault_lang: zh-TW\n")
    FileUtils.mkdir_p('_data')
    FileUtils.cp_r(File.join(__dir__, '../_data/locales'), '_data')
    FileUtils.mkdir_p('assets/img/posts/example')
    name = '2026-01-01-example.md'
    { 'zh-TW' => 'cover.webp', 'en' => 'cover.en.webp', 'zh-CN' => 'cover-zh-cn.webp' }.each do |lang, cover|
      folder = lang == 'zh-TW' ? '' : "#{lang}/"
      FileUtils.mkdir_p(["_posts/#{folder}", "_tabs/#{folder}"])
      FileUtils.touch("assets/img/posts/example/#{cover}")
      File.write("_posts/#{folder}#{name}", <<~POST)
        ---
        title: #{lang}
        description: #{lang}
        date: 2026-01-01 10:00:00 +0800
        tags: [example]
        categories: [#{lang}]
        media_subpath: /assets/img/posts/example/
        image: { path: #{cover}, alt: #{lang} }
        pin: true
        ---
        #{lang}
      POST
      File.write("_tabs/#{folder}about.md", "---\norder: 1\nsidebar: false\n---\n#{lang}\n")
    end
    File.write('_tabs/archives.md', "---\nlayout: archives\norder: 2\n---\n")
    check

    # 中文描述固定 200 字，只有英文描述有上限。
    FileUtils.cp_r('assets/img/posts/example', 'assets/img/posts/length')
    write = lambda do |date, title, description|
      Dir['_posts/**/*-length.md'].each { |path| File.delete(path) }
      ['', 'zh-CN/', 'en/'].map do |folder|
        text = folder == 'en/' ? description : '長' * 200
        post = File.read("_posts/#{folder}#{name}").gsub('example', 'length').sub('2026-01-01', date)
                   .sub(/^title: .*/, "title: \"#{title}\"").sub(/^description: .*/, "description: \"#{text}\"")
        "_posts/#{folder}#{date}-length.md".tap { |path| File.write(path, post) }
      end
    end
    # “ ” – 各算 1，其餘 27 字各算 2，合計 57。
    title = "“#{'全' * 23}，한あ✅”–"
    write.call('2026-12-24', "#{title}a", 'a' * 161)
    check
    original, chinese, english = write.call('2026-12-25', "#{title}a", 'a' * 161)
    check("[zh-TW] #{original}: title 字寬 58，上限 57", "[zh-CN] #{chinese}: title 字寬 58，上限 57",
          "[en] #{english}: title 字寬 58，上限 57", "[en] #{english}: description 長度 161，上限 160")
    write.call('2026-12-25', title, 'a' * 160)
    check

    file = "_posts/en/#{name}"
    post = File.read(file)
    File.delete(file)
    check("[en] #{file}: 缺少譯文")
    File.write(file, post.sub("pin: true\n", ''))
    check("[en] #{file}: pin 與原文不同")
    File.write(file, post)

    duplicate = '_posts/zh-CN/2026-01-02-example.md'
    FileUtils.cp("_posts/zh-CN/#{name}", duplicate)
    check("[zh-CN] #{duplicate}: 重複 slug example", "_posts/zh-CN/#{name}")
    File.delete(duplicate)

    File.delete('assets/img/posts/example/cover.en.webp')
    check("[en] #{file}: image.path 找不到封面")
    FileUtils.touch('assets/img/posts/example/cover.en.webp')

    File.write(file, post.sub('10:00', '11:00').sub('[example]', '[other]')
                         .sub('cover.en.webp', 'cover.zh-CN.webp').sub('alt: en', 'alt: ""'))
    File.delete('_tabs/zh-CN/about.md')
    File.write('_tabs/en/about.md', "---\norder: 1\n---\n")
    locale = '_data/locales/zh-TW.yml'
    data = YAML.safe_load_file(locale)
    data.fetch('search').delete('results')
    File.write(locale, YAML.dump(data))
    check("[en] #{file}: date", "[en] #{file}: tags", "[en] #{file}: image.path", "[en] #{file}: image.alt",
          '[en] _tabs/en/about.md: 缺少內文', '[en] _tabs/en/about.md: sidebar',
          '[zh-CN] _tabs/zh-CN/about.md: 缺少譯文', "[zh-TW] #{locale}: search.results")
  end
end

puts '三語來源檢查的回歸測試通過'
