# frozen_string_literal: true

require "net/http"

# Proxies llms.txt from the marketing site to maintain a single source of truth.
# Caches the response for 1 hour to reduce load on the marketing site.
class LlmsController < ApplicationController
  # Cache the llms.txt content for 1 hour
  CACHE_DURATION = 1.hour

  def show
    content = fetch_llms_txt
    if content
      render plain: content, content_type: "text/plain; charset=utf-8"
    else
      render plain: "# llms.txt unavailable", status: :service_unavailable
    end
  end

  private

  def fetch_llms_txt
    Rails.cache.fetch("llms_txt", expires_in: CACHE_DURATION) do
      fetch_from_marketing_site
    end
  rescue StandardError => e
    Rails.logger.error("Failed to fetch llms.txt: #{e.message}")
    nil
  end

  def fetch_from_marketing_site
    marketing_url = Rails.application.config.site[:marketing_url]
    uri = URI.parse("#{marketing_url}/llms.txt")

    response = Net::HTTP.get_response(uri)
    response.is_a?(Net::HTTPSuccess) ? response.body : nil
  end
end
