Pod::Spec.new do |s|
  s.name           = 'WatchLink'
  s.version        = '0.0.0'
  s.summary        = 'Spike: watch link'
  s.description    = 'Spike: watch link'
  s.license        = 'UNLICENSED'
  s.author         = 'Freio Labs'
  s.homepage       = 'https://knowmejournal.com'
  s.platforms      = { :ios => '16.4' }
  s.swift_version  = '5.9'
  s.source         = { git: 'https://github.com/morahan/KnowMe.git' }
  s.static_framework = true
  s.dependency 'ExpoModulesCore'
  s.frameworks = 'WatchConnectivity'
  s.source_files = "**/*.{h,m,swift}"
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
