# frozen_string_literal: true

require 'nokogiri'
require 'uri'

# 兩支檢查都以檔案路徑決定頁型和本頁網址，不能從正在驗證的標籤推算。
class SitePage
  attr_reader :file, :path, :doc, :head, :url

  def self.each(root, lang, config, failures, head_only: false)
    prefix = lang == config['default_lang'] ? '' : "/#{lang}"
    origin = "#{config['url']}#{config['baseurl']}#{prefix}"
    # 排除共用的獨立 HTML、網站驗證檔，預設語系也不能重複掃到譯文。
    excluded = ['assets/']
    excluded.concat((config['languages'] - [lang]).map { |l| "#{l}/" }) if prefix.empty?
    files = Dir["#{root}/**/index.html", "#{root}/404.html"].reject do |file|
      file.delete_prefix("#{root}/").start_with?(*excluded)
    end
    %w[index.html blog/index.html newsletter/index.html].each do |required|
      failures << "#{root}/#{required}: 缺少頁面" unless File.file?("#{root}/#{required}")
    end
    failures << "#{root}/posts/: 沒有文章" if Dir["#{root}/posts/*/index.html"].empty?
    # 舊分頁只替搬家前存在的頁碼留轉址，不能從現在的分頁總數推算。
    Dir[File.expand_path('../page[0-9]*.html', __dir__)].each do |source|
      file = "#{root}/#{File.basename(source, '.html')}/index.html"
      failures << "#{file}: 缺少舊分頁轉址" unless File.file?(file)
    end
    files.each do |file|
      path = file.delete_prefix(root).delete_suffix('index.html')
      html = File.read(file)
      html = html.partition(/<body\b/i).first if head_only
      page = new(file, path, origin, html, failures)
      if path.match?(%r{\A/page\d+/\z})
        page.check_redirect(root)
      else
        page.check('canonical', page.head.css('link[rel="canonical"]')) { |n| page.local?(n['href']) }
        page.check('og:url', page.head.css('meta[property="og:url"]')) { |n| page.local?(n['content']) }
        yield page
      end
    end
    files.size
  end

  def initialize(file, path, origin, html, failures)
    @file = file
    @path = path
    @origin = origin
    @url = "#{origin}#{path}"
    @failures = failures
    @doc = Nokogiri::HTML5(html, nil, 'UTF-8')
    @head = @doc.at_css('head')
  end

  def post?
    path.start_with?('/posts/')
  end

  def local?(value)
    URI.decode_uri_component(value.to_s) == url
  end

  def check(field, values, count = 1)
    if values.size != count
      @failures << "#{@file}: #{field} 應有 #{count} 個，實際 #{values.size} 個"
    elsif block_given? && !values.all? { |value| yield value }
      @failures << "#{@file}: #{field} 內容不符"
    end
  end

  def check_redirect(root)
    target = "#{@origin}/blog#{path}"
    check('canonical', head.css('link[rel="canonical"]')) { |n| n['href'] == target }
    check('refresh', head.css('meta[http-equiv="refresh"]')) { |n| n['content'] == "0; url=#{target}" }
    check('robots', head.css('meta[name="robots"]')) { |n| n['content'] == 'noindex' }
    @failures << "#{@file}: 轉址目標不存在 #{target}" unless File.file?("#{root}/blog#{path}index.html")
  end
end
