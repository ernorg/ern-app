# frozen_string_literal: true

# Base class for all service objects
# Provides common patterns like self.call and standardized result objects
#
# Usage:
#   class MyService < ServiceBase
#     def initialize(arg1, arg2)
#       @arg1 = arg1
#       @arg2 = arg2
#     end
#
#     def call
#       # Do work...
#       success(data: some_data)
#       # or
#       failure(error: "Something went wrong")
#     end
#   end
#
#   result = MyService.call(arg1, arg2)
#   if result.success?
#     puts result.data
#   else
#     puts result.error
#   end
class ServiceBase
  # Result object returned by all services
  # Responds to success? and failed? and can hold arbitrary data
  class Result
    attr_reader :data

    def initialize(success:, **data)
      @success = success
      @data = data
    end

    def success?
      @success
    end

    def failed?
      !@success
    end

    # Allow accessing result data as methods
    # e.g., result.user, result.error, etc.
    def method_missing(method_name, *args, &)
      if @data.key?(method_name)
        @data[method_name]
      else
        super
      end
    end

    def respond_to_missing?(method_name, include_private = false)
      @data.key?(method_name) || super
    end
  end

  # Class method that instantiates and calls the service
  # Forwards all arguments to initialize
  def self.call(...)
    new(...).call
  end

  # Subclasses must implement this method
  def call
    raise NotImplementedError, "#{self.class} must implement #call"
  end

  private

  # Returns a successful result with optional data
  def success(**data)
    Result.new(success: true, **data)
  end

  # Returns a failed result with optional data (typically includes :error)
  def failure(**data)
    Result.new(success: false, **data)
  end
end
