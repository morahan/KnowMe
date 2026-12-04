#!/usr/bin/ruby
# Adds the Apple Watch UI test target to the generated ios/ project. Run after `expo prebuild`
# (see `just watch-walk`). ios/ is never committed. Running it again replaces the target.
require 'xcodeproj'

root = File.expand_path('..', __dir__)
project_path = File.join(root, 'ios/KnowMe.xcodeproj')
name = 'KnowMeWatchUITests'
project = Xcodeproj::Project.open(project_path)
app = project.targets.find { |t| t.name == 'KnowMeWatch' } or abort 'add-watch-uitests: no KnowMeWatch target. Run `just prebuild` first.'
project.targets.select { |t| t.name == name }.each do |old|
  old.product_reference&.remove_from_project
  old.remove_from_project
end
project.main_group.children.select { |g| g.display_name == name }.each(&:remove_from_project)

target = project.new_target(:ui_test_bundle, name, :watchos, '11.0', nil, :swift)
group = project.main_group.new_group(name)
# The walk reads the same generated words the app shows.
sources = Dir[File.join(root, 'targets/watch-uitests/*.swift')].sort + [File.join(root, 'targets/watch/Generated/Brand.swift')]
target.add_file_references(sources.map { |path| group.new_file(path) })
target.add_dependency(app)
target.build_configurations.each do |config|
  config.build_settings.merge!(
    'TEST_TARGET_NAME' => app.name,
    'PRODUCT_NAME' => '$(TARGET_NAME)',
    'PRODUCT_BUNDLE_IDENTIFIER' => 'com.freiolabs.knowme.watchkitapp.uitests',
    'GENERATE_INFOPLIST_FILE' => 'YES',
    'SWIFT_VERSION' => '5.0',
    'SDKROOT' => 'watchos',
    'TARGETED_DEVICE_FAMILY' => '4',
    'WATCHOS_DEPLOYMENT_TARGET' => '11.0',
  )
end
project.save

scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app)
scheme.add_test_target(target)
scheme.save_as(project_path, name, true)
puts "added #{name}"
