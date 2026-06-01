ENV["BUNDLE_GEMFILE"] ||= File.expand_path("../Gemfile", __dir__)

env_local = File.expand_path("../.env.local", __dir__)
if File.exist?(env_local)
  File.foreach(env_local) do |line|
    line.strip!
    next if line.empty? || line.start_with?("#")

    key, value = line.split("=", 2)
    next unless key && value

    key = key.strip
    value = value.strip.gsub(/\A["']|["']\z/, "")
    ENV[key] = value
  end
end

require "bundler/setup" # Set up gems listed in the Gemfile.
require "bootsnap/setup" # Speed up boot time by caching expensive operations.
