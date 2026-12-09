#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint lw_player_ios.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'lw_player_ios'
  s.version          = '1.0.0'
  s.summary          = 'iOS implementation of lw_player.'
  s.description      = <<-DESC
iOS implementation of lw_player based on FSPlayer.
                       DESC
  s.homepage         = 'https://github.com/yxgfcrp/lwplayer/tree/main/packages/lw_player_ios'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'yxgfcrp' => 'yxgfcrp@https://github.com/yxgfcrp/lwplayer' }
  s.source           = { :path => '.' }
  s.source_files     = 'lw_player_ios/Sources/lw_player_ios/**/*'
  
  s.dependency 'Flutter'
  s.dependency 'FSPlayer', '~> 1.1.4'

  s.platform = :ios, '13.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end

