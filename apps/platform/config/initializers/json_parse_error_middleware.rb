# frozen_string_literal: true

require "rack/multipart"

module App
  class JsonParseErrorMiddleware
    PARSE_ERRORS = [
      ActionDispatch::Http::Parameters::ParseError
    ].freeze

    def initialize(app)
      @app = app
    end

    def call(env)
      @app.call(env)
    rescue *PARSE_ERRORS => e
      request = ActionDispatch::Request.new(env)
      raise e unless request.path == "/api" || request.path.start_with?("/api/")

      Rails.logger.warn(
        "[JsonParseErrorMiddleware] Invalid JSON payload path=#{request.path} request_id=#{env["action_dispatch.request_id"]}"
      )
      [ 400, {}, [] ]
    end
  end
end

Rails.application.config.middleware.insert_after Rack::Cors, App::JsonParseErrorMiddleware
