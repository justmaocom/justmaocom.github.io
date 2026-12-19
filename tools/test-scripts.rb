#!/usr/bin/env ruby
# ruby tools/test-scripts.rb。所有測試資料都放在暫存目錄。
require 'fileutils'
require 'open3'
require 'tmpdir'

def check(*expected)
  _, errors, status = Open3.capture3(RbConfig.ruby, File.join(__dir__, 'check-scripts.rb'))
  if expected.empty?
    abort errors unless status.success?
    return
  end
  abort "錯誤的來源通過了檢查：#{expected}" if status.success?
  expected.each do |message|
    abort "沒有回報 #{message}\n#{errors}" unless errors.include?(message)
  end
end

def config(*entries)
  File.write('_config.yml', "exclude_from_localization:\n#{entries.map { |entry| "  - #{entry}\n" }.join}")
end

Dir.mktmpdir do |root|
  Dir.chdir(root) do
    FileUtils.mkdir_p(%w[assets/js/data _includes])
    FileUtils.touch(%w[assets/js/a.js assets/js/b.js assets/js/data/search.json])
    worker = "---\npermalink: /sw.min.js\n---\nself.registration.unregister();\n"
    File.write('assets/js/sw-unregister.js', worker)
    listed = %w[assets/lib assets/js/a.js assets/js/b.js assets/js/sw-unregister.js]
    config(*listed)
    valid_include = <<~HTML
      <!-- 載入 assets/js/b.js -->
      <script src="{{ '/assets/js/a.js' | versioned | relative_url }}"></script>
      <script src="{{ site.baseurl }}{{ '/assets/js/b.js' | versioned }}"></script>
    HTML
    File.write('_includes/scripts.html', valid_include)
    check

    config(*listed - ['assets/js/a.js'], 'assets/js/gone.js')
    check('assets/js/a.js: 沒有列在 _config.yml 的 exclude_from_localization',
          '_config.yml: exclude_from_localization 的 assets/js/gone.js 不是 assets/js/ 下的腳本')
    config(*listed, 'assets/js')
    check('_config.yml: exclude_from_localization 的 assets/js 涵蓋 assets/js/data/search.json')
    config(*listed)

    File.write('_includes/scripts.html', valid_include.sub(" | versioned | relative_url }}", " | relative_url }}"))
    check("_includes/scripts.html:2: assets/js/a.js 沒有經過 versioned 濾鏡，改成 {{ '/assets/js/a.js' | versioned | relative_url }}")
    File.write('_includes/scripts.html', valid_include.sub(/^.*b\.js' \| versioned.*\n/, ''))
    check('assets/js/b.js: 沒有樣板載入')
    File.write('_includes/scripts.html', valid_include)

    File.write('assets/js/sw-unregister.js', worker.sub('/sw.min.js', '/sw.js'))
    check('assets/js/sw-unregister.js: front matter 的 permalink 要是 /sw.min.js，實際是 "/sw.js"')
    File.delete('assets/js/sw-unregister.js')
    check('assets/js/sw-unregister.js: 檔案不存在，回訪讀者的舊 service worker 會一直留著')
  end
end

puts '本站腳本檢查的回歸測試通過'
