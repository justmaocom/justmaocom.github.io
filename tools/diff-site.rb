#!/usr/bin/env ruby
#
# 建置 <base-ref> 與目前的工作目錄，逐檔比對兩份成品，證明改動只影響預期的檔案。
#
# 兩份都以 JEKYLL_ENV=production 建置在暫存目錄，比對前先遮掉每次建置都會變的內容（NORMALIZE）。
# 要建兩次，只在 PR 驗證時手動跑，不接進 tools/test.sh。
#
# Usage: ruby tools/diff-site.rb <base-ref> [--allow <glob>]...
#   --allow 可重複，符合的路徑（相對於建置根目錄，含只在一邊出現的檔案）不算失敗
#   結束碼：0 沒有未允許的差異，1 有未允許的差異，2 用法錯誤或建置失敗

require 'fileutils'
require 'optparse'
require 'tmpdir'

ROOT = File.expand_path('..', __dir__)
GLOB_FLAGS = File::FNM_PATHNAME | File::FNM_EXTGLOB | File::FNM_DOTMATCH

# [路徑, 要遮掉的內容, 取代成, :sub 或 :gsub]
NORMALIZE = [
  [%r{(?:\A|/)assets/js/data/swconf\.js\z}, /cacheName: 'chirpy-\d+'/, "cacheName: 'chirpy-0'", :sub],
  [%r{(?:\A|/)sw\.min\.js\z}, /swconf\.js\?v=\d+/, 'swconf.js?v=0', :sub],
  # 只換第一個，即 feed 本身的 site.time；各篇的 <updated> 來自 last_modified_at，要留著比
  [%r{(?:\A|/)feed\.xml\z}, %r{<updated>[^<]*</updated>}, '<updated>0</updated>', :sub],
  # Sass 從來源目錄算相對路徑，base（暫存目錄）與 head 的來源目錄深度不同，開頭的 ../ 數量就不同
  [/\.css\.map\z/, %r{"(?:\.\./)+}, '"', :gsub],
].freeze

def fail_with(message)
  warn message
  exit 2
end

def files(dir)
  Dir.glob('**/*', File::FNM_DOTMATCH, base: dir).select { |rel| File.file?(File.join(dir, rel)) }
end

def normalized(dir, rel)
  NORMALIZE.reduce(File.binread(File.join(dir, rel))) do |data, (path, pattern, replacement, method)|
    rel.match?(path) ? data.public_send(method, pattern, replacement) : data
  end
end

def text?(data)
  !data.include?("\0") && data.dup.force_encoding('UTF-8').valid_encoding?
end

def first_difference(a, b)
  lo = 0
  hi = [a.bytesize, b.bytesize].min
  while lo < hi
    mid = (lo + hi + 1) / 2
    a.byteslice(0, mid) == b.byteslice(0, mid) ? lo = mid : hi = mid - 1
  end
  lo -= 1 while lo.positive? && (a.getbyte(lo).to_i & 0xC0) == 0x80
  lo
end

def context(data, pos)
  from = [pos - 320, 0].max
  before = data.byteslice(from, pos - from).force_encoding('UTF-8').scrub.chars.last(80).join
  after = data.byteslice(pos, 320).force_encoding('UTF-8').scrub[0, 80]
  (before + after).gsub("\n", '\n')
end

allow = []
parser = OptionParser.new do |o|
  o.banner = 'Usage: ruby tools/diff-site.rb <base-ref> [--allow <glob>]...'
  o.on('--allow GLOB', 'Ignore differences in paths matching GLOB (repeatable)') { |g| allow << g }
end
begin
  base_ref, *extra = parser.parse(ARGV)
rescue OptionParser::ParseError => e
  fail_with("#{ e.message }\n#{ parser.banner }")
end
fail_with(parser.banner) if base_ref.nil? || !extra.empty?

tmp = Dir.mktmpdir
src = File.join(tmp, 'src')
running = {}
begin
  system('git', '-C', ROOT, 'worktree', 'add', '--quiet', '--detach', src, base_ref) ||
    fail_with("git worktree add failed for #{ base_ref }")

  sides = { 'base' => src, 'head' => ROOT }
  sides.each do |side, dir|
    # 明寫 BUNDLE_GEMFILE 與 BUNDLE_LOCKFILE：以 bundle exec 執行本工具時，Bundler 4 兩個都會匯出，
    # 少蓋一個，base 的建置就會讀寫 head 的 Gemfile 或 Gemfile.lock
    env = {
      'JEKYLL_ENV' => 'production',
      'BUNDLE_GEMFILE' => File.join(dir, 'Gemfile'),
      'BUNDLE_LOCKFILE' => File.join(dir, 'Gemfile.lock'),
    }
    # 自成一個 process group：polyglot 每個語系 fork 一個子行程，中止時要整組結束，否則它們會在刪掉暫存目錄後繼續寫入
    running[side] = Process.spawn(env, 'bundle', 'exec', 'jekyll', 'b', '-d', File.join(tmp, side),
                               chdir: dir, pgroup: true, %i[out err] => File.join(tmp, "#{ side }.log"))
  end
  sides.each_key do |side|
    _, status = Process.wait2(running[side])
    running.delete(side)
    next if status.success? && File.file?(File.join(tmp, side, 'index.html'))

    warn File.read(File.join(tmp, "#{ side }.log"))
    fail_with("#{ side } build failed")
  end

  base_out = File.join(tmp, 'base')
  head_out = File.join(tmp, 'head')
  base_files = files(base_out).to_set
  head_files = files(head_out).to_set
  results = (base_files | head_files).sort.filter_map do |rel|
    next [:only_base, rel] unless head_files.include?(rel)
    next [:only_head, rel] unless base_files.include?(rel)

    a = normalized(base_out, rel)
    b = normalized(head_out, rel)
    [:differs, rel, a, b] unless a == b
  end

  labels = { only_base: 'only in base', only_head: 'only in head', differs: 'differs' }
  results.sort_by! { |kind, rel| [labels.keys.index(kind), rel] }
  allowed = 0
  results.each do |kind, rel, a, b|
    ok = allow.any? { |g| File.fnmatch?(g, rel, GLOB_FLAGS) }
    allowed += 1 if ok
    puts "#{ labels[kind] }: #{ rel }#{ ' (allowed)' if ok }"
    next if ok || kind != :differs || !text?(a) || !text?(b)

    pos = first_difference(a, b)
    puts "  base: #{ context(a, pos) }", "  head: #{ context(b, pos) }"
  end
  puts results.empty? ? '0 differences' : "#{ results.size } differences (#{ allowed } allowed)"
  exit(results.size == allowed ? 0 : 1)
rescue StandardError => e
  fail_with("#{ e.class }: #{ e.message }")
ensure
  running.each_value do |pid|
    Process.kill('KILL', -pid)
  rescue SystemCallError
    nil
  ensure
    Process.wait(pid) rescue nil
  end
  system('git', '-C', ROOT, 'worktree', 'remove', '--force', src, %i[out err] => File::NULL)
  system('git', '-C', ROOT, 'worktree', 'prune')
  FileUtils.rm_rf(tmp)
end
