# Compares every screenshot in the store listing with the file that was sent, by checksum and in order.
# Fails when a file did not arrive, is not the one that was sent, or is in another place.
require 'digest'
require 'fastlane'
require 'supply'
require 'supply/options'
Supply.config = FastlaneCore::Configuration.create(Supply::Options.available_options, { package_name: ENV.fetch('PACKAGE_NAME'), json_key: '/key.json' })
client = Supply::Client.make_from_config
client.begin_edit(package_name: ENV.fetch('PACKAGE_NAME'))
problems = []
Dir['/in/android/*/images/*'].sort.each do |folder|
  language, type = folder.split('/').values_at(3, 5)
  sent = Dir["#{folder}/*.{png,jpg,jpeg}"].sort
  store = client.fetch_images(image_type: type, language: language).map(&:sha256)
  problems << "#{language} #{type}: #{sent.size} files sent, #{store.size} in the store" unless sent.size == store.size
  sent.each_with_index do |file, i|
    same = store[i] == Digest::SHA256.file(file).hexdigest
    puts "#{language}  #{type}  #{File.basename(file)}  #{same ? 'same file' : 'NOT the file sent'}"
    problems << "not the file sent: #{language} #{type} #{File.basename(file)}" unless same
  end
end
client.abort_current_edit # nothing was changed here
abort "Problems:\n  #{problems.join("\n  ")}" unless problems.empty?
