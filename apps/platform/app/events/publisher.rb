# frozen_string_literal: true

# Helper module for publishing events using ActiveSupport::Notifications
# Include this module in classes where you want to publish events
#
# Usage:
#   class MyService
#     include Publisher
#
#     def do_something
#       # ... do work ...
#       publish_event("my.event.name", { key: "value" })
#     end
#   end
module Publisher
  # Publish an event
  # @param event_name [String] The name of the event
  # @param payload [Hash] Optional payload data to pass to subscribers
  def publish_event(event_name, payload = {})
    ActiveSupport::Notifications.instrument(event_name, payload)
  end

  # Publish an event and measure its duration
  # @param event_name [String] The name of the event
  # @param payload [Hash] Optional payload data to pass to subscribers
  # @param block [Proc] The block to execute and measure
  # @return The return value of the block
  def instrument_event(event_name, payload = {}, &block)
    ActiveSupport::Notifications.instrument(event_name, payload, &block)
  end
end
