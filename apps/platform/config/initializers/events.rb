# frozen_string_literal: true

# Load all event subscribers from app/events
# This ensures all subscribers are registered when the application starts
Rails.application.config.to_prepare do
  # Load publisher module
  require_dependency Rails.root.join("app/events/publisher.rb")

  # # Eager load services first to ensure they're available when subscribers reference them
  Dir[Rails.root.join("app/services/**/*.rb")].sort.each do |file|
    require_dependency file
  end

  # Load all subscribers recursively (one subscriber per action in event folders)
  # Structure: app/events/{event_type}/{action}/{action}_subscriber.rb
  Dir[Rails.root.join("app/events/**/*_subscriber.rb")].sort.each do |file|
    require_dependency file
  end
end
