# frozen_string_literal: true

# Base class for all event subscribers
# Provides a clean interface for subscribing to ActiveSupport::Notifications events
#
# Usage:
#   class MySubscriber < BaseSubscriber
#     subscribe_to "my.event.name" do |event|
#       # Handle the event
#       # event.name - event name
#     end
#
#     subscribe_to "another.event" do |event|
#       # Handle another event
#     end
#   end
class BaseSubscriber
  class << self
    # Subscribe to a specific event name
    # @param event_name [String] The event name to subscribe to
    # @param block [Proc] The block to execute when the event is published
    def subscribe_to(event_name, &block)
      ActiveSupport::Notifications.subscribe(event_name) do |name, start, finish, id, payload|
        event = Event.new(name, start, finish, id, payload)
        block.call(event)
      end
    end

    # Subscribe to events matching a pattern (using regex)
    # @param pattern [Regexp] The pattern to match event names
    # @param block [Proc] The block to execute when a matching event is published
    def subscribe_to_pattern(pattern, &block)
      ActiveSupport::Notifications.subscribe(pattern) do |name, start, finish, id, payload|
        event = Event.new(name, start, finish, id, payload)
        block.call(event)
      end
    end
  end

  # Event wrapper that provides a clean interface to event data
  class Event
    attr_reader :name, :start_time, :finish_time, :id, :payload

    def initialize(name, start_time, finish_time, id, payload)
      @name = name
      @start_time = start_time
      @finish_time = finish_time
      @id = id
      @payload = payload || {}
    end

    # Duration of the event in seconds
    def duration
      finish_time - start_time
    end

    # Access payload data with method syntax
    def [](key)
      payload[key]
    end

    # Check if payload has a key
    def key?(key)
      payload.key?(key)
    end
  end
end
