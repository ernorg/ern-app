# frozen_string_literal: true

module Testnet
  class BaseService < ServiceBase
    def self.call(...)
      if ENV["APP_REAL_ENV"]&.downcase == "production"
        Result.new(success: false, error: "Testnet services are disabled in production")
      else
        super
      end
    end
  end
end
