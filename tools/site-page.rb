# frozen_string_literal: true

require 'json'
require 'nokogiri'
require 'uri'

# tools/check-seo.rb 與 tools/check-i18n.rb 共用：讀成品、解析 JSON-LD、執行規則並記下失敗。
# 一輪檢查裡每個檔案只讀一次，HTML 與 JSON-LD 也只解析一次。

# 預期值以 === 比對，可以是一般的值、Regexp、Range、類別，或下面三種。訊息會印出它們的 inspect。
StartsWith = Data.define(:prefixes) do
  def self.[](*prefixes) = new(prefixes)
  def ===(value) = value.is_a?(String) && value.start_with?(*prefixes)
  def inspect = "以 #{prefixes.map(&:inspect).join(' 或 ')} 開頭"
end

EndsWith = Data.define(:suffix) do
  def ===(value) = value.is_a?(String) && value.end_with?(suffix)
  def inspect = "以 #{suffix.inspect} 結尾"
end

# 值要存在，而且不符合 value
Not = Data.define(:value) do
  def ===(other) = !other.nil? && !(value === other)
  def inspect = "不是 #{value.inspect}"
end

class SiteCheck
  def initialize(site_dir, config)
    @site_dir = site_dir
    @origin = "#{config['url']}#{config['baseurl']}"
    @default_lang = config['default_lang']
    @languages = config['languages']
    @failures = []
    @pages = {}
  end

  # 檔案不存在時回傳 nil
  def page(file)
    @pages.fetch(file) do
      @pages[file] = (SitePage.new(self, file, File.read(file), *locate(file)) if File.file?(file))
    end
  end

  def fail(file, message)
    @failures << "#{file}: #{message}"
  end

  # 超過 200 字的值從第一個不同處前面開始印，否則截斷後兩邊可能一模一樣
  def expect(file, label, actual, expected)
    return if expected === actual

    want = expected.inspect
    got = actual.inspect
    start = 0
    if [want, got].any? { |text| text.size > 200 }
      same = (0...[want.size, got.size].min).find { |i| want[i] != got[i] } || [want.size, got.size].min
      start = [same - 40, 0].max
    end
    fail(file, "#{label} 預期 #{clip(want, start)}，實際 #{clip(got, start)}")
  end

  # 例外記成這個檔案的失敗，附上類別、訊息與 tools/ 裡的行號，其餘檢查照常進行
  def guard(file, label)
    yield
  rescue StandardError => e
    where = e.backtrace_locations&.find { |location| location.path.start_with?(__dir__) }
    fail(file, "#{label} #{e.class}: #{e.message}#{" (#{File.basename(where.path)}:#{where.lineno})" if where}")
  end

  # 規則回傳 { 欄位 => [實際值, 預期值] }，每個不符的欄位各記一行
  def rule(file, name)
    page = page(file) or return fail(file, "#{name} 缺少檔案")
    guard(file, name) do
      yield(page).each { |field, (actual, expected)| expect(file, "#{name} #{field}", actual, expected) }
    end
  end

  # 兩支檢查都以檔案路徑決定頁型和本頁網址，不能從正在驗證的標籤推算。
  def each_page(lang)
    root = lang == @default_lang ? @site_dir : "#{@site_dir}/#{lang}"
    # 排除 assets/ 下共用的獨立 HTML，預設語系也不能重複掃到譯文。
    excluded = ['assets/']
    excluded.concat((@languages - [lang]).map { |l| "#{l}/" }) if lang == @default_lang
    files = Dir["#{root}/**/index.html", "#{root}/404.html"].reject do |file|
      file.delete_prefix("#{root}/").start_with?(*excluded)
    end
    %w[index.html blog/index.html newsletter/index.html].each do |required|
      fail("#{root}/#{required}", '缺少頁面') unless File.file?("#{root}/#{required}")
    end
    fail("#{root}/posts/", '沒有文章') if Dir["#{root}/posts/*/index.html"].empty?
    # 舊分頁只替搬家前存在的頁碼留轉址，不能從現在的分頁總數推算。
    Dir[File.expand_path('../page[0-9]*.html', __dir__)].each do |source|
      file = "#{root}/#{File.basename(source, '.html')}/index.html"
      fail(file, '缺少舊分頁轉址') unless File.file?(file)
    end
    files.each do |file|
      page = page(file)
      if page.path.match?(%r{\A/page\d+/\z})
        page.check_redirect
      else
        page.check('canonical', page.head.css('link[rel="canonical"]'), page.url) { |n| URI.decode_uri_component(n['href'].to_s) }
        page.check('og:url', page.head.css('meta[property="og:url"]'), page.url) { |n| URI.decode_uri_component(n['content'].to_s) }
        guard(file, '逐頁檢查') { yield page }
      end
    end
    files.size
  end

  def finish
    abort @failures.join("\n") unless @failures.empty?
  end

  private

  # 非預設語系的檔案在 <site_dir>/<lang>/ 下，網址帶 /<lang> 前綴
  def locate(file)
    relative = file.delete_prefix(@site_dir)
    prefix = (@languages - [@default_lang]).map { |lang| "/#{lang}" }.find { |dir| relative.start_with?("#{dir}/") }.to_s
    ["#{@origin}#{prefix}", relative.delete_prefix(prefix).delete_suffix('index.html')]
  end

  def clip(text, start)
    "#{"…" if start.positive?}#{text[start, 200]}#{"…" if text.size > start + 200}"
  end
end

# 一個建置出的檔案。path 是它在語系目錄下的路徑，index.html 省略檔名。
class SitePage
  attr_reader :file, :path, :url, :text

  def initialize(check, file, text, origin, path)
    @check = check
    @file = file
    @text = text
    @origin = origin
    @path = path
    @url = "#{origin}#{path}"
  end

  def doc
    @doc ||= Nokogiri::HTML5(text, nil, 'UTF-8')
  end

  def head
    doc.at_css('head')
  end

  def post?
    path.start_with?('/posts/')
  end

  # <head> 裡的每段 JSON-LD。任一段解析失敗或不是物件，之後每次讀取都丟出同一個例外，
  # 用到它的規則都會失敗並帶上原因，不會拿到少一段的結果而誤判通過。
  def json_ld
    @json_ld ||= begin
      head.css('script[type="application/ld+json"]').map do |script|
        data = JSON.parse(script.text, allow_duplicate_key: false)
        data.is_a?(Hash) ? data : raise(TypeError, "JSON-LD 應為物件，實際是 #{data.class}")
      end
    rescue JSON::ParserError, TypeError => e
      e
    end
    raise @json_ld if @json_ld.is_a?(Exception)

    @json_ld
  end

  # seo-tag 輸出的那段，排在 BreadcrumbList 與 FAQPage 前面
  def main_ld
    json_ld.first or raise KeyError, '沒有 JSON-LD'
  end

  # nodes 要剛好 count 個；有 block 時，每個 node 經 block 取出的值都要符合 expected
  def check(field, nodes, expected = nil, count: 1)
    return @check.fail(file, "#{field} 應有 #{count} 個，實際 #{nodes.size} 個") if nodes.size != count
    return unless block_given?

    @check.guard(file, field) { nodes.each { |node| @check.expect(file, field, yield(node), expected) } }
  end

  def check_redirect
    target = "#{@origin}/blog#{path}"
    check('canonical', head.css('link[rel="canonical"]'), target) { |n| n['href'] }
    check('refresh', head.css('meta[http-equiv="refresh"]'), "0; url=#{target}") { |n| n['content'] }
    check('robots', head.css('meta[name="robots"]'), 'noindex') { |n| n['content'] }
    @check.fail(file, "轉址目標不存在 #{target}") unless File.file?("#{File.dirname(file, 2)}/blog#{path}index.html")
  end
end
