Pod::Spec.new do |s|
  s.name             = 'watch_bridge'
  s.version          = '0.1.0'
  s.summary          = 'Watch transport for Family Hug.'
  s.homepage         = 'https://familyhug.vn'
  s.license          = { :type => 'Proprietary' }
  s.author           = { 'Family Hug' => 'dev@familyhug.vn' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '16.0'
  s.swift_version    = '5.0'
  s.frameworks       = 'WatchConnectivity'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
end
