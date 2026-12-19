#!/usr/bin/env ruby
#
# Check for changed posts
#
# 文章在建立之後還有其他 commit 時，把最後一次修改的時間寫進 last_modified_at。
# 頁面上的「更新於」、JSON-LD 的 dateModified 與 sitemap 的 lastmod 都讀這個欄位。
#
# .lastmod-ignore-revs 列出的 commit 不算修改，用來排除圖片轉檔這類沒有動到內容的批次變更，
# 否則所有文章會同時顯示成剛更新過。

IGNORED_REVS = begin
  File.readlines(File.expand_path('../.lastmod-ignore-revs', __dir__), chomp: true)
      .map { |line| line.sub(/#.*/, '').strip }
      .reject(&:empty?)
rescue Errno::ENOENT
  []
end

# --cc 讓解衝突的合併 commit 也列出檔名，與逐篇 git log 的結果相同。
# shortcut: git 依整個 pathspec 簡化合併歷史，分支上改過又還原、或合併時被捨棄的修改會算成修改（逐篇查詢不會），
# 遇到時把那些 SHA 加進 .lastmod-ignore-revs。
commits_by_path = nil

Jekyll::Hooks.register :site, :after_reset do
  commits_by_path = nil
end

Jekyll::Hooks.register :posts, :post_init do |post|

  commits_by_path ||= begin
    commit = nil
    IO.popen(['git', '-C', post.site.source, '-c', 'core.quotePath=false', 'log', '--cc', '--no-renames', '--relative', '--name-only',
              '--pretty=format:%x00%H %ad', '--date=iso', '--', '_posts', '_drafts'], &:read)
      .lines(chomp: true).each_with_object(Hash.new { |table, path| table[path] = [] }) do |line, table|
        if line.start_with?("\0") then commit = line[1..].split(' ', 2)
        elsif !line.empty? then table[line] << commit
        end
      end
  end

  *edits, _creation = commits_by_path[post.relative_path]
  _sha, date = edits.find { |sha, _date| !IGNORED_REVS.include?(sha) }

  post.data['last_modified_at'] = date if date

end
