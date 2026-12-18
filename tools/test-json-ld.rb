#!/usr/bin/env ruby
# bundle exec ruby tools/test-json-ld.rb。不必先建置。
# 同一份 JSON-LD 分別寫成 seo-tag 的緊湊格式，以及加上空白、鍵的順序倒過來的格式，
# 跑過 pages 或 documents 的全部 post_render hook（含 _plugins/seo-hook.rb），兩者解析後要相同，且只改了指定的欄位。
require 'bundler/setup'
require 'jekyll'
require 'json'

SCRIPT = %r{<script type="application/ld\+json">(.*?)</script>}m

# 與 jekyll 指令相同，先載入 Gemfile 的 jekyll_plugins，Site.new 再載入 _plugins
Jekyll::PluginManager.require_from_bundler
site = Jekyll::Site.new(Jekyll.configuration('source' => File.expand_path('..', __dir__), 'quiet' => true))
site.prepare # polyglot 在這裡設定語系
site.read
origin = "#{site.config['url']}#{site.baseurl}"

def reorder(value)
  value.is_a?(Hash) ? value.to_a.reverse.to_h { |key, item| [key, reorder(item)] } : value
end

def render(doc, data)
  [JSON.generate(data), JSON.pretty_generate(reorder(data))].map do |json|
    doc.output = %(<head><script type="application/ld+json">#{json}</script></head>)
    Jekyll::Hooks.trigger(doc.is_a?(Jekyll::Document) ? :documents : :pages, :post_render, doc)
    [JSON.parse(doc.output[SCRIPT, 1]), doc.output]
  end.then { |(compact, _), (spaced, html)| [compact, spaced, html] }
end

def expect(name, condition)
  abort "#{name}：結果不符" unless condition
end

author = { '@type' => 'Person', 'name' => 'JustMao', 'url' => "#{origin}/about/" }
post = site.posts.docs.first
url = "#{origin}#{post.url}"
input = {
  '@context' => 'https://schema.org', '@type' => 'BlogPosting', 'author' => author, 'headline' => 'Title',
  'image' => { '@type' => 'imageObject', 'url' => "#{origin}/assets/img/cover.webp", 'height' => 630 },
  'mainEntityOfPage' => { '@type' => 'WebPage', '@id' => url }, 'url' => url
}
compact, spaced = render(post, input)
expect('文章：空白與鍵的順序不同', compact == spaced)
expect('文章：只改指定欄位', compact.except('inLanguage', 'publisher', 'image') == input.except('image'))
image = compact['image']
expect('文章：圖片型別', image['@type'] == 'ImageObject')
expect('文章：圖片原有欄位', image.slice(*input['image'].keys).except('@type') == input['image'].except('@type'))
expect('文章：補上的欄位', compact['inLanguage'] == site.active_lang && compact['publisher'] == author &&
                           image['acquireLicensePage'] == url)

about = site.collections['tabs'].docs.find { |doc| doc.url == '/about/' }
input = {
  '@context' => 'https://schema.org', '@type' => 'WebSite', 'author' => author, 'name' => 'JustMao',
  'description' => 'About', 'datePublished' => '2026-01-01T00:00:00+08:00', 'url' => "#{origin}/about/"
}
compact, spaced = render(about, input)
expect('關於頁：空白與鍵的順序不同', compact == spaced)
expect('關於頁：改成 ProfilePage', compact['@type'] == 'ProfilePage' && !compact.key?('datePublished') &&
                                 compact['mainEntity'] == author.merge('name' => 'JustMao', 'description' => 'About'))

home = site.pages.find { |page| page.url == '/' }
site.config['alternate_name'] = 'Alias'
input = { '@context' => 'https://schema.org', '@type' => 'WebSite', 'name' => 'JustMao', 'url' => "#{origin}/" }
compact, spaced = render(home, input)
expect('首頁：空白與鍵的順序不同', compact == spaced)
expect('首頁：只補 alternateName', compact == input.merge('alternateName' => 'Alias'))

page = site.pages.find { |page| page.url == '/404.html' }
input = { '@context' => 'https://schema.org', '@type' => 'WebPage', 'headline' => 'A & B', 'url' => "#{origin}/404.html" }
_, _, html = render(page, input)
expect('沒有改動的 JSON-LD', html[SCRIPT, 1] == JSON.pretty_generate(reorder(input)))

puts 'JSON-LD 的回歸測試通過'
