#!/usr/bin/env ruby
# 檢查 repo 文件（docs/、README、skill）裡的相對連結：目標要是 git 追蹤的檔案或目錄，
# 錨點要對得上目標 Markdown 的標題。文章、草稿與 tab 的連結是站內網址，不在檢查範圍。
# 在 repo 根目錄執行 bundle exec ruby tools/check-doc-links.rb。
require 'kramdown'
require 'kramdown-parser-gfm'
require 'pathname'
require 'uri'

def parse(path)
  Kramdown::Document.new(File.read(path, encoding: 'UTF-8'), input: 'GFM')
end

def elements(element, &block)
  yield element
  element.children.each { |child| elements(child, &block) }
end

tracked = IO.popen(%w[git ls-files -z], &:read).force_encoding('UTF-8').split("\0")
abort 'git ls-files 失敗' unless $?.success?
docs = tracked.select { |path| path.end_with?('.md') && !path.start_with?('_posts/', '_drafts/', '_tabs/') }
# kramdown 的 GFM 標題 id 與 GitHub 相同，只有標題含 `--`、`<<` 這類會轉成排版符號的寫法時不同。
anchors = Hash.new do |hash, path|
  ids = []
  elements(parse(path).root) { |e| ids << e.attr['id'] if e.type == :header }
  hash[path] = ids
end

errors = []
count = 0
docs.each do |doc|
  elements(parse(doc).root) do |e|
    link = e.attr['href'] || e.attr['src']
    next unless link && %i[a img html_element].include?(e.type)
    next if link.empty? || link.start_with?('/') || link.match?(/\A[a-z][a-z0-9+.-]*:/i)

    count += 1
    where = "#{doc}:#{e.options[:location]}"
    begin
      file, anchor = link.sub(/\?[^#]*/, '').split('#', 2).map { |part| URI.decode_uri_component(part) }
    rescue ArgumentError
      errors << "#{where}: #{link} 的百分比編碼無效"
      next
    end
    target = file.to_s.empty? ? doc : Pathname(File.dirname(doc)).join(file).cleanpath.to_s
    if target != '.' && !tracked.include?(target) && tracked.none? { |path| path.start_with?("#{target}/") }
      errors << "#{where}: #{link} 指向 git 沒有追蹤的檔案 #{target}"
    elsif !anchor.to_s.empty? && target.end_with?('.md') && !anchors[target].include?(anchor)
      errors << "#{where}: #{link} 在 #{target} 找不到標題錨點 ##{anchor}"
    end
  end
end
abort errors.join("\n") unless errors.empty?

puts "文件連結檢查通過：#{docs.size} 份文件、#{count} 個相對連結"
