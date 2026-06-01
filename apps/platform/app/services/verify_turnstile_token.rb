# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

# Service to verify Cloudflare Turnstile tokens
class VerifyTurnstileToken < ServiceBase
  TURNSTILE_VERIFY_URL = "https://challenges.cloudflare.com/turnstile/v0/siteverify"

  def initialize(token, remote_ip = nil)
    @token = token
    @remote_ip = remote_ip
  end

  def call
    return failure(error: "Turnstile token is required") if @token.blank?

    secret_key = ENV.fetch("TURNSTILE_SECRET_KEY", nil)
    return failure(error: "Turnstile secret key not configured") if secret_key.blank?

    response = verify_with_cloudflare(secret_key)

    if response["success"] == true
      success(verified: true, response:)
    else
      error_messages = response["error-codes"] || [ "Verification failed" ]
      failure(error: "Turnstile verification failed: #{error_messages.join(', ')}")
    end
  rescue StandardError => e
    Rails.logger.error "[VerifyTurnstileToken] Failed to verify token: #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    failure(error: "Failed to verify Turnstile token: #{e.message}")
  end

  private

  def verify_with_cloudflare(secret_key)
    uri = URI.parse(TURNSTILE_VERIFY_URL)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.read_timeout = 10
    http.open_timeout = 5

    request = Net::HTTP::Post.new(uri.request_uri)
    request.set_form_data(
      secret: secret_key,
      response: @token,
      remoteip: @remote_ip
    )

    response = http.request(request)
    JSON.parse(response.body)
  end
end
