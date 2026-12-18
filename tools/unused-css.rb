#!/usr/bin/env ruby
#
# 列出編譯後樣式表裡用不到的 selector 與自訂屬性，依來源 Sass 檔分組。
#
# 判斷是保守的，拿不準就算用到：
# - selector 裡的每個 class、id、標籤名與屬性名都在下列來源出現過，就算用到，不檢查它們是否以這個結構出現在同一頁。
# - :not()、:is()、:has() 等函式裡的 selector 與屬性值不看。
# - 來源：建置成品的 HTML（含內嵌腳本）、頁面載入的 JS（assets/js 與 assets/lib，SKIP_JS 除外）、
#   版型與 include 裡加了引號的詞（只在某些條件下輸出的標記，例如 embed），
#   以及文章 Markdown 寫得出來、現有文章不一定用到的寫法（KEEP_*、Rouge 的 token class）。
#
# 經由 @extend 合併進同一條規則的 selector，來源會指到 placeholder 所在的檔案。
#
# Usage: bundle exec ruby tools/unused-css.rb [site_dir]
#   site_dir 是 _site 加上 baseurl，預設 _site；要先以 JEKYLL_ENV=production 建置，非 production 不含 Bootstrap

require 'json'
require 'nokogiri'
require 'rouge'
require 'set'

ROOT = File.expand_path('..', __dir__)
CSS = 'assets/css/jekyll-theme-chirpy.css'

# docs/chirpy-post-authoring.md 列出的文章寫法（提示框、圖片的位置與深淺色、程式碼區塊的選項）、
# Chirpy 示範文章直接寫在 Markdown 裡的 filepath、rounded-10 與圖片寬度 w-50、w-75，以及 Kramdown 的註腳
KEEP_CLASSES = %w[prompt-tip prompt-info prompt-warning prompt-danger left right normal dark light shadow nolineno
                  filepath rounded-10 w-50 w-75 footnotes footnote reversefootnote].freeze
# Kramdown 與文章內嵌 HTML 產生得出來的元素
KEEP_TAGS = %w[abbr audio blockquote del details dl dd dt figcaption figure h1 h2 h3 h4 h5 h6 hr iframe ins kbd mark ol s sub
               summary sup table tbody td tfoot th thead tr video].freeze

# 這兩個函式庫的字串會讓 .access、#search-results 這種名稱算成用到，所以不掃：
# - AI 搜尋元件畫在 shadow DOM 裡，頁面的樣式碰不到。
# - Mermaid 的字串有大量自然語言。它畫的 SVG 在頁面裡，但本站樣式只指到 .mermaid 與 svg，不指到 SVG 內部的 class。
#   要替那些 class 寫樣式時，先把它移出這份清單。
SKIP_JS = %w[assets/lib/mermaid/ assets/lib/ai-search-snippet/].freeze

Rule = Struct.new(:selector, :media, :pos)
Decl = Struct.new(:name, :pos)
WORD = /[A-Za-z_][\w-]*/

def fail_with(message)
  warn message
  exit 2
end

# 回傳一般規則與自訂屬性宣告。位置的欄以 UTF-16 計，與 source map 相同
def parse(css)
  chars = css.chars
  rules = []
  decls = []
  stack = []
  buf = +''
  start = nil
  line = 0
  col = 0
  depth = 0
  i = 0
  advance = lambda do |c|
    if c == "\n"
      line += 1
      col = 0
    else
      col += c.ord > 0xFFFF ? 2 : 1
    end
  end
  while i < chars.size
    c = chars[i]
    if c == '/' && chars[i + 1] == '*'
      j = i + 2
      j += 1 until j >= chars.size || (chars[j] == '*' && chars[j + 1] == '/')
      chars[i...(j + 2)].each(&advance)
      i = j + 2
      next
    end
    start ||= [line, col] unless c.match?(/[\s\uFEFF]/) # Dart Sass 在含非 ASCII 字元的檔首加上 BOM
    if c == '"' || c == "'"
      j = i + 1
      j += chars[j] == '\\' ? 2 : 1 while j < chars.size && chars[j] != c
      chars[i..j].each(&advance)
      buf << chars[i..j].join
      i = j + 1
      next
    end
    case c
    when '(' then depth += 1
    when ')' then depth -= 1
    end
    if depth.zero? && c == '{'
      prelude = buf.strip
      parent = stack.last
      if !prelude.start_with?('@') && !parent&.start_with?('@keyframes', '@-webkit-keyframes', '@font-face')
        rules << Rule.new(prelude, stack.grep(/\A@/).join(' '), start)
      end
      stack.push(prelude)
      buf = +''
      start = nil
    elsif depth.zero? && (c == ';' || c == '}')
      decls << Decl.new(buf.strip[/\A--[\w-]+/], start) if buf.strip.start_with?('--')
      stack.pop if c == '}'
      buf = +''
      start = nil
    elsif c != "\uFEFF"
      buf << c
    end
    advance.call(c)
    i += 1
  end
  [rules, decls]
end

VLQ = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'.each_char.with_index.to_h

def vlq(segment)
  values = []
  value = 0
  shift = 0
  segment.each_char do |ch|
    digit = VLQ.fetch(ch)
    value += (digit & 31) << shift
    if digit & 32 == 32
      shift += 5
    else
      values << (value & 1 == 1 ? -(value >> 1) : value >> 1)
      value = 0
      shift = 0
    end
  end
  values
end

# source map v3 的 mappings 解成 [[產生的行, 欄, 來源檔, 來源行], ...]，排好序給 origin 二分搜尋
def mappings(map)
  sources = map['sources'].map { |s| s[%r{(?:_sass|assets)/.*}] || s }
  out = []
  src = src_line = 0
  map['mappings'].split(';', -1).each_with_index do |line, gen_line|
    gen_col = 0
    line.split(',').each do |segment|
      v = vlq(segment)
      gen_col += v[0]
      next if v.size < 4

      src += v[1]
      src_line += v[2]
      out << [gen_line, gen_col, sources[src], src_line + 1]
    end
  end
  out.sort_by { |m| m[0, 2] }
end

def origin(maps, pos)
  i = maps.bsearch_index { |m| ([m[0], m[1]] <=> pos) == 1 } || maps.size
  i.zero? ? ['?', 0] : maps[i - 1][2..]
end

# 逗號分隔的 selector list，括號裡的逗號不拆
def split_selectors(prelude)
  parts = [+'']
  depth = 0
  prelude.each_char do |c|
    depth += 1 if '(['.include?(c)
    depth -= 1 if ')]'.include?(c)
    c == ',' && depth.zero? ? parts << +'' : parts.last << c
  end
  parts.map(&:strip)
end

def names(selector)
  s = selector.dup
  # 函式型 pseudo-class 連同括號整段拿掉，括號可能有巢狀
  while (m = s.match(/::?[\w-]+\(/))
    depth = 0
    j = m.end(0) - 1
    j += 1 until (depth += { '(' => 1, ')' => -1 }.fetch(s[j], 0)).zero?
    s[m.begin(0)..j] = ''
  end
  attrs = s.scan(/\[\s*([\w-]+)/).flatten
  s = s.gsub(/\[[^\]]*\]/, '').gsub(/::?[\w-]+/, '')
  {
    class: s.scan(/\.((?:[\w-]|\\.)+)/).flatten.map { |n| n.gsub(/\\(.)/, '\1') },
    id: s.scan(/#((?:[\w-]|\\.)+)/).flatten.map { |n| n.gsub(/\\(.)/, '\1') },
    tag: s.gsub(/[.#](?:[\w-]|\\.)+/, ' ').scan(/(?<![\w-])([a-zA-Z][\w-]*)/).flatten.map(&:downcase),
    attr: attrs.map(&:downcase),
  }
end

site = File.expand_path(ARGV.fetch(0, '_site'))
css_path = File.join(site, CSS)
fail_with "#{css_path} 不存在，先以 JEKYLL_ENV=production 建置" unless File.file?(css_path)
css = File.read(css_path, encoding: 'UTF-8')
# shortcut: 以有沒有 Bootstrap 判斷是不是 production 建置，拿掉 Bootstrap 時這行一起拿掉
fail_with '樣式表沒有 Bootstrap，請以 JEKYLL_ENV=production 建置' unless css.include?('Bootstrap')
maps = mappings(JSON.parse(File.read("#{css_path}.map")))
rules, decls = parse(css)

seen = { class: Set.new(KEEP_CLASSES), id: Set.new, tag: Set.new(KEEP_TAGS), attr: Set.new }
Rouge::Token.each_token { |token| seen[:class] << token.shortname unless token.shortname.empty? }
html = Dir.glob('**/*.html', base: site).map { |rel| File.read(File.join(site, rel), encoding: 'UTF-8') }
inline_js = []
html.each do |text|
  Nokogiri::HTML5(text).traverse do |node|
    next unless node.element?

    # JSON-LD 也是 <script>，內容是文章摘要，不收
    inline_js << node.text if node.name == 'script' && !node['src'] && node['type'].to_s.match?(/\A(|text\/javascript|module)\z/)

    seen[:tag] << node.name.downcase
    node.attribute_nodes.each { |a| seen[:attr] << a.name.downcase }
    seen[:class].merge(node['class'].to_s.split)
    seen[:id] << node['id'] if node['id']
  end
end
all_js = Dir.glob('assets/{js,lib}/**/*.js', base: site).to_h { |rel| [rel, File.read(File.join(site, rel), encoding: 'UTF-8')] }
js = all_js.reject { |rel, _| rel.start_with?(*SKIP_JS) }.values + inline_js
templates = Dir.glob('{_layouts,_includes}/**/*.html', base: ROOT).map { |rel| File.read(File.join(ROOT, rel)) }
# class、id 與元素名稱只能經由 JS 的字串進到頁面，只認字串裡的詞，否則 location.search 會讓 search 元素算成用到。
# 屬性名另外收 JS 的所有識別字，因為 el.hidden = true 這類寫法也會加上屬性
identifiers = Set.new
quoted = Set.new
tags = Set.new
prefixes = Set.new
js.each do |text|
  identifiers.merge(text.scan(WORD))
  # el.dataset.bsTheme 對應 data-bs-theme
  identifiers.merge(text.scan(/dataset\.(\w+)/).flatten.map { |n| "data-#{n.gsub(/[A-Z]/) { "-#{_1.downcase}" }}" })
  text.scan(/"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|`[^`]*`/) do |q|
    quoted.merge(q.scan(WORD))
    tags.merge(q.scan(WORD).map(&:downcase))
    # 字串結尾是 - 的是相接出來的 class 前綴，例如 tocbot 的 `node-name--${n.nodeName}`
    prefixes.merge(q.scan(WORD).select { |w| w.end_with?('-') })
  end
end
# 版型的元素名稱只認 <標籤>，否則 role="search" 會讓 search 元素算成用到
templates.each do |text|
  text.scan(/"[^"]*"|'[^']*'/) do |q|
    quoted.merge(q.scan(WORD))
    prefixes.merge(q.scan(WORD).select { |w| w.end_with?('-') })
  end
  seen[:tag].merge(text.scan(/<([a-zA-Z][\w-]*)/).flatten.map(&:downcase))
end
%i[class id].each { |kind| seen[kind].merge(quoted) }
seen[:tag].merge(tags)
seen[:attr].merge(identifiers.map(&:downcase)).merge(quoted.map(&:downcase))

used = lambda do |selector|
  names(selector).all? do |kind, list|
    list.all? { |n| seen[kind].include?(n) || (kind == :class && prefixes.any? { |p| n.start_with?(p) }) }
  end
end

unused = Hash.new { |h, k| h[k] = [] }
total = 0
rules.each do |rule|
  file, line = origin(maps, rule.pos)
  fail_with "source map 對不到 #{rule.selector}" if file == '?'
  split_selectors(rule.selector).each do |selector|
    total += 1
    unused[file] << [line, selector, rule.media] unless used.call(selector)
  end
end
# 每一頁都有 #main-wrapper，它被列進來表示收集名稱的部分壞了
fail_with '判斷有誤：#main-wrapper 被列為沒用到' if unused.values.flatten(1).any? { |_, selector, _| selector == '#main-wrapper' }

# 自訂屬性會穿過 shadow DOM（例如 AI 搜尋元件的 --search-snippet-*），所以 JS 全部都看
referenced = Set.new
[css.scan(/var\(\s*(--[\w-]+)/).flatten, *html.map { |t| t.scan(/--[\w-]+/) }, *all_js.values.map { |t| t.scan(/--[\w-]+/) }]
  .each { |list| referenced.merge(list) }
dead_props = decls.reject { |d| referenced.include?(d.name) }.group_by(&:name)

unused.sort.each do |file, list|
  puts "#{file}（#{list.size} 個）"
  list.each { |line, selector, media| puts "  #{line}\t#{selector}#{"\t#{media}" unless media.empty?}" }
end
unless dead_props.empty?
  puts "沒有被引用的自訂屬性（#{dead_props.size} 個）"
  dead_props.sort.each do |name, list|
    puts "  #{name}\t#{list.map { |d| origin(maps, d.pos).join(':') }.uniq.join(' ')}"
  end
end
puts "合計：#{total} 個 selector 中 #{unused.values.sum(&:size)} 個沒用到；#{dead_props.size} 個自訂屬性沒有被引用"
