#!/usr/bin/env ruby
# 在 Polyglot 以預設語系補缺頁之前，依檔名比對各語系的來源。
# 在 repo 根目錄執行 ruby tools/check-content.rb。
require 'date'
require 'yaml'

# 檔名日期從這天起的文章才檢查長度，規則見 docs/chirpy-post-authoring.md。
LENGTH_SINCE = '2026-12-25'
# East Asian Width 是 W 或 F 的字元。Ruby 沒有內建這個屬性，這裡只列標題會用到的中日韓文字、全形標點與 emoji。
WIDE = /[\p{Emoji_Presentation}\u2E80-\u303E\u3041-\u3247\u3250-\uA4CF\uAC00-\uD7A3\uF900-\uFAFF\uFE30-\uFE6B\uFF01-\uFF60\uFFE0-\uFFE6\u{20000}-\u{3FFFD}&&[^\u{1F1E6}-\u{1F1FF}]]/

def text?(value)
  value.is_a?(String) && !value.strip.empty?
end

def strings?(value)
  value.is_a?(Array) && !value.empty? && value.all? { |item| text?(item) }
end

def read_page(path, lang, errors)
  file = "[#{lang}] #{path}"
  match = File.read(path).match(/\A---[ \t]*\r?\n(.*?)^---[ \t]*\r?$\n?(.*)\z/m)
  data = YAML.safe_load(match[1], permitted_classes: [Date, Time]) if match
  unless data.is_a?(Hash)
    errors << "#{file}: 缺少 front matter 或格式錯誤"
    return
  end
  [data, text?(match[2])]
rescue Psych::Exception, ArgumentError => e
  errors << "#{file}: front matter 解析失敗 #{e.message}"
  nil
end

def check_post(file, lang, name, data, slugs, errors)
  match = name.match(/\A(\d{4}-\d{2}-\d{2})-(.+)\.(?:md|markdown)\z/)
  unless match && Date.valid_date?(*match[1].split('-').map(&:to_i))
    errors << "#{file}: 檔名應為 YYYY-MM-DD-<slug>.md 或 .markdown"
    return
  end

  # permalink 是 /posts/:title/，不同日期也會撞到同一個網址。
  slug = data.fetch('slug', match[2]).to_s
  if slugs.key?(slug)
    errors << "#{file}: 重複 slug #{slug}，另一份是 #{slugs[slug]}"
  end
  slugs[slug] = file

  %w[title description].each do |key|
    errors << "#{file}: #{key} 必須是非空字串" unless text?(data[key])
  end
  if match[1] >= LENGTH_SINCE
    title, description = data.values_at('title', 'description').map(&:to_s)
    width = title.size + title.scan(WIDE).size
    errors << "#{file}: title 字寬 #{width}，上限 57" if width > 57
    errors << "#{file}: description 長度 #{description.size}，上限 160" if lang == 'en' && description.size > 160
  end
  %w[categories tags].each do |key|
    errors << "#{file}: #{key} 必須是非空字串陣列" unless strings?(data[key])
  end
  unless [true, false].include?(data.fetch('pin', false))
    errors << "#{file}: pin 必須是 true 或 false"
  end

  expected = "/assets/img/posts/#{slug}/"
  errors << "#{file}: media_subpath 應為 #{expected}" unless data['media_subpath'] == expected
  image = data['image']
  %w[path alt].each do |key|
    errors << "#{file}: image.#{key} 必須是非空字串" unless image.is_a?(Hash) && text?(image[key])
  end

  if image.is_a?(Hash) && text?(image['path']) && !File.file?(".#{expected}#{image['path']}")
    errors << "#{file}: image.path 找不到封面 #{expected}#{image['path']}"
  end

  date = data['date']
  if date.is_a?(Date) || date.is_a?(Time)
    data['date'] = date.to_datetime
  elsif text?(date) && date.match?(/\A\d{4}-\d{2}-\d{2}/)
    data['date'] = DateTime.parse(date)
  else
    errors << "#{file}: 缺少 date 或日期無效"
  end
rescue Date::Error
  errors << "#{file}: 日期無效 date=#{date.inspect}"
end

def compare_post(file, lang, data, original, errors)
  %w[date tags pin slug].each do |key|
    default = key == 'pin' ? false : nil
    expected = original.fetch(key, default)
    actual = data.fetch(key, default)
    errors << "#{file}: #{key} 與原文不同，應為 #{expected.inspect}，實際為 #{actual.inspect}" unless actual == expected
  end

  # 有些舊文共用封面，另有舊版 cover-en.webp、cover-zh-cn.webp 的命名。
  return unless original['image'].is_a?(Hash) && data['image'].is_a?(Hash)

  path = original['image']['path']
  return unless text?(path)

  stem = File.basename(path, '.*')
  allowed = [path, "#{stem}.#{lang}.webp", "#{stem}-#{lang.downcase}.webp"]
  errors << "#{file}: image.path 應為 #{allowed.join(' 或 ')}" unless allowed.include?(data['image']['path'])
end

def check_pages(dir, languages, default, errors)
  dirs = languages.to_h { |lang| [lang, lang == default ? dir : "#{dir}/#{lang}"] }
  pages = Hash.new { |hash, name| hash[name] = {} }
  slugs = languages.to_h { |lang| [lang, {}] }
  Dir["#{dir}/**/*.{md,markdown}"].each do |path|
    lang = dirs.key(File.dirname(path))
    unless lang
      errors << "#{path}: 不在 _config.yml 指定的語系目錄"
      next
    end

    name = File.basename(path)
    file = "[#{lang}] #{path}"
    pages[name][lang] = read_page(path, lang, errors)
    data, = pages[name][lang]
    next unless data

    errors << "#{file}: lang 與目錄不符" unless data.fetch('lang', lang) == lang
    check_post(file, lang, name, data, slugs[lang], errors) if dir == '_posts'
  end

  pages.each do |name, versions|
    # 純 layout 的 tab 只需原文，標題由各語系的 tabs.<檔名> 提供。
    needs_body = dir == '_posts' || versions.values.compact.any?(&:last)
    original = versions.dig(default, 0)
    dirs.each do |lang, folder|
      file = "[#{lang}] #{folder}/#{name}"
      unless versions.key?(lang)
        errors << "#{file}: 缺少#{lang == default ? '原文' : '譯文'}" if needs_body || lang == default
        next
      end

      data, body = versions[lang]
      next unless data

      errors << "#{file}: 缺少內文" if needs_body && !body
      next unless original && lang != default

      if dir == '_posts'
        compare_post(file, lang, data, original, errors)
      else
        %w[order sidebar footer].each do |key|
          errors << "#{file}: #{key} 與原文不同" unless data[key] == original[key]
        end
      end
    end
  end
  pages.keys
end

def locale_keys(data, prefix = '')
  data.flat_map do |key, value|
    path = "#{prefix}#{key}"
    value.is_a?(Hash) ? locale_keys(value, "#{path}.") : [[path, value]]
  end
end

def check_locales(languages, tabs, errors)
  locales = {}
  languages.each do |lang|
    path = "_data/locales/#{lang}.yml"
    data = YAML.safe_load_file(path)
    unless data.is_a?(Hash)
      errors << "[#{lang}] #{path}: locale 格式錯誤"
      next
    end
    locales[lang] = locale_keys(data).to_h
  rescue Errno::ENOENT, Psych::Exception => e
    errors << "[#{lang}] #{path}: #{e.message}"
  end

  # 取聯集才能抓出預設語系漏掉的鍵。英文量詞分單複數，另有封存月份格式。
  measures = %w[categories.category_measure categories.post_measure]
  english = measures.product(%w[singular plural]).map { |parts| parts.join('.') } + ['df.archives.strftime']
  common = locales.values.flat_map(&:keys).uniq - measures - english
  common |= %w[tabs.home tabs.blog]
  common |= tabs.map { |name| "tabs.#{File.basename(name, '.*')}" }
  locales.each do |lang, values|
    required = common + (lang == 'en' ? english : measures)
    required.each do |key|
      value = values[key]
      # ALTCHA 刻意用空字串關閉重複提示。
      valid = case key
              when 'newsletter.altcha.waitAlert' then value.is_a?(String)
              when 'ai_search.modal.loadingMessages' then strings?(value)
              else text?(value)
              end
      errors << "[#{lang}] _data/locales/#{lang}.yml: #{key} 缺少或格式錯誤" unless valid
    end
  end
end

config = YAML.safe_load_file('_config.yml')
languages = config.fetch('languages')
default = config.fetch('default_lang')
abort '_config.yml: languages 須包含 default_lang' unless languages.include?(default)

errors = []
posts = check_pages('_posts', languages, default, errors)
tabs = check_pages('_tabs', languages, default, errors)
check_locales(languages, tabs, errors)
abort errors.join("\n") unless errors.empty?

puts "來源檢查通過：#{languages.join('、')}，#{posts.size} 篇文章、#{tabs.size} 個分頁及 locale 鍵"
