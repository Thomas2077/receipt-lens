Pod::Spec.new do |s|
  s.name           = 'ScreenOcr'
  s.version        = '1.0.0'
  s.summary        = 'On-device OCR with Vision'
  s.description    = 'On-device OCR with Vision'
  s.author         = ''
  s.homepage       = 'https://docs.expo.dev/modules/'
  s.platforms      = { :ios => '16.4' }
  s.source         = { git: '' }
  s.static_framework = true
  s.dependency 'ExpoModulesCore'
  s.source_files = '**/*.{h,m,swift}'
end
