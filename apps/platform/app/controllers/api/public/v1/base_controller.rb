# frozen_string_literal: true

module Api
  module Public
    module V1
      class BaseController < ActionController::API
        rescue_from ActiveRecord::RecordNotFound, with: :not_found
        rescue_from ArgumentError, with: :bad_request

        private

        def not_found
          render json: { error: "Not found" }, status: :not_found
        end

        def bad_request(exception)
          message = Rails.env.production? ? "Invalid request parameters" : exception.message
          render json: { error: message }, status: :bad_request
        end
      end
    end
  end
end
