# Checks the screenshots against the rules of Google Play: language, number of files, format and size.
# fastlane checks none of this itself.
# https://support.google.com/googleplay/android-developer/answer/9866151
require 'fastlane'
require 'fastimage'
require 'supply'
MINIMUM = { 'phoneScreenshots' => 2, 'sevenInchScreenshots' => 4, 'tenInchScreenshots' => 4 }.freeze
LANGUAGES = Supply::Languages::ALL_LANGUAGES.map { |l| l.tr('_', '-') }
problems = []
total = 0
Dir['/in/android/*/images/*'].sort.each do |folder|
  language, type = folder.split('/').values_at(3, 5)
  problems << "#{language}: Google Play has no such language" unless LANGUAGES.include?(language)
  files = Dir["#{folder}/*.{png,jpg,jpeg}"].sort
  problems << "#{language} #{type}: #{files.size} files, the store takes #{MINIMUM[type]} to 8" unless files.size.between?(MINIMUM[type], 8)
  files.each do |file|
    total += 1
    name = "#{language}  #{type}  #{File.basename(file)}"
    short, long = FastImage.size(file)&.minmax
    next problems << "#{name}: not an image" unless short
    puts "#{name}  #{FastImage.size(file).join(' x ')}"
    smallest = type == 'phoneScreenshots' ? 320 : 1080
    problems << "#{name}: the sides must be #{smallest} to 3840 px" if short < smallest || long > 3840
    problems << "#{name}: the long side is more than 2.3 times the short one" if long > short * 2.3
    problems << "#{name}: larger than 8 MB" if File.size(file) > 8 * 1024 * 1024
    # Byte 25 of a PNG is its colour type: 4 and 6 have an alpha channel.
    problems << "#{name}: has an alpha channel" if FastImage.type(file) == :png && [4, 6].include?(File.binread(file, 1, 25).ord)
  end
end
problems << 'No screenshots found' if total.zero?
abort "Problems:\n  #{problems.join("\n  ")}" unless problems.empty?
puts "#{total} screenshots"
