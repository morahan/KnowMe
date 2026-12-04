#!/usr/bin/ruby
# Adds the UI test targets to the generated ios/ project: the Apple Watch walk and the phone
# side of the link walk. Run after `expo prebuild` (see `just watch-walk`). ios/ is never
# committed. Running it again replaces the targets.
require 'xcodeproj'

root = File.expand_path('..', __dir__)
project_path = File.join(root, 'ios/KnowMe.xcodeproj')
project = Xcodeproj::Project.open(project_path)
watch = project.targets.find { |t| t.name == 'KnowMeWatch' } or abort 'add-watch-uitests: no KnowMeWatch target. Run `just prebuild` first.'
# The walks read the same generated words the watch shows.
brand = File.join(root, 'targets/watch/Generated/Brand.swift')

tests = [
  { name: 'KnowMeWatchUITests', platform: :watchos, os: '11.0', folder: 'targets/watch-uitests', app: watch,
    settings: { 'SDKROOT' => 'watchos', 'TARGETED_DEVICE_FAMILY' => '4', 'WATCHOS_DEPLOYMENT_TARGET' => '11.0' } },
  # Finds the installed phone app by bundle id, so it builds in seconds and needs no app target.
  { name: 'KnowMePhoneUITests', platform: :ios, os: '16.4', folder: 'targets/phone-uitests', app: nil,
    settings: { 'SDKROOT' => 'iphoneos', 'TARGETED_DEVICE_FAMILY' => '1,2', 'IPHONEOS_DEPLOYMENT_TARGET' => '16.4' } },
]

tests.each do |test|
  project.targets.select { |t| t.name == test[:name] }.each do |old|
    old.product_reference&.remove_from_project
    old.remove_from_project
  end
  project.main_group.children.select { |g| g.display_name == test[:name] }.each(&:remove_from_project)

  target = project.new_target(:ui_test_bundle, test[:name], test[:platform], test[:os], nil, :swift)
  group = project.main_group.new_group(test[:name])
  sources = Dir[File.join(root, test[:folder], '*.swift')].sort + [brand]
  target.add_file_references(sources.map { |path| group.new_file(path) })
  target.add_dependency(test[:app]) if test[:app]
  target.build_configurations.each do |config|
    config.build_settings.merge!(
      'PRODUCT_NAME' => '$(TARGET_NAME)',
      'PRODUCT_BUNDLE_IDENTIFIER' => "com.freiolabs.knowme.#{test[:name].downcase}",
      'GENERATE_INFOPLIST_FILE' => 'YES',
      'SWIFT_VERSION' => '5.0',
    )
    config.build_settings.merge!(test[:settings])
    config.build_settings['TEST_TARGET_NAME'] = test[:app].name if test[:app]
  end
  project.save

  scheme = Xcodeproj::XCScheme.new
  scheme.add_build_target(test[:app]) if test[:app]
  scheme.add_test_target(target)
  scheme.save_as(project_path, test[:name], true)
  puts "added #{test[:name]}"
end
