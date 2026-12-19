#!/usr/bin/env ruby
# 檢查本站腳本（assets/js/*.js）的設定與引用，規則見 docs/theme.md 的「本站的 JS」。
# 在 repo 根目錄執行 ruby tools/check-scripts.rb，修改後執行 ruby tools/test-scripts.rb。
require 'yaml'

# 舊 service worker 的更新檢查固定讀 /sw.min.js，網址不能改也不能帶版本參數。
PINNED_PERMALINKS = { 'assets/js/sw-unregister.js' => '/sw.min.js' }.freeze
SEARCH_INDEX = 'assets/js/data/search.json'
SCRIPT_URL = %r{/(assets/js/[\w.-]+\.js)\b(['"]\s*\|\s*versioned\b)?}

errors = []
scripts = Dir['assets/js/*.js'].sort
entries = Array(YAML.load_file('_config.yml')['exclude_from_localization'])
setting = '_config.yml 的 exclude_from_localization'

(scripts - entries).each { |script| errors << "#{script}: 沒有列在 #{setting}，每個語系會各輸出一份" }
(entries.grep(%r{\Aassets/js/}) - scripts - PINNED_PERMALINKS.keys).each do |entry|
  errors << "_config.yml: exclude_from_localization 的 #{entry} 不是 assets/js/ 下的腳本，刪掉這一行"
end
# polyglot 以路徑開頭比對，列目錄會連同每個語系的搜尋索引一起排除
entries.select { |entry| SEARCH_INDEX.start_with?(entry) || File.fnmatch?(entry, SEARCH_INDEX) }.each do |entry|
  errors << "_config.yml: exclude_from_localization 的 #{entry} 涵蓋 #{SEARCH_INDEX}，它每個語系要各一份，改成逐一列出腳本"
end

loaded = []
Dir['{_includes,_layouts,_tabs}/**/*.{html,md}', '*.html'].sort.each do |file|
  File.foreach(file).with_index(1) do |line, number|
    line.scan(SCRIPT_URL) do |script, versioned|
      loaded << script
      next if versioned

      errors << "#{file}:#{number}: #{script} 沒有經過 versioned 濾鏡，改成 {{ '/#{script}' | versioned | relative_url }}"
    end
  end
end

(scripts - PINNED_PERMALINKS.keys - loaded).each do |script|
  errors << "#{script}: 沒有樣板載入，引用時寫 {{ '/#{script}' | versioned | relative_url }}；不用了就刪掉它與 #{setting} 的那一行"
end
PINNED_PERMALINKS.each do |script, permalink|
  next errors << "#{script}: 檔案不存在，回訪讀者的舊 service worker 會一直留著" unless File.file?(script)

  front = YAML.safe_load(File.read(script)[/\A---\s*\n(.*?)^---/m, 1].to_s) || {}
  actual = front['permalink']
  errors << "#{script}: front matter 的 permalink 要是 #{permalink}，實際是 #{actual.inspect}" unless actual == permalink
end

abort errors.join("\n") unless errors.empty?

puts "本站腳本檢查通過：#{scripts.size} 支，#{PINNED_PERMALINKS.size} 支不用 <script> 載入"
