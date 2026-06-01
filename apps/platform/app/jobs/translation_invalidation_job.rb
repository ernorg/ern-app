# frozen_string_literal: true

class TranslationInvalidationJob < ApplicationJob
  queue_as :default

  MAX_ATTEMPTS = 10
  BATCH_SIZE = 50

  def perform
    marketing_base_url = ENV["MARKETING_REVALIDATION_URL"]
    marketing_secret = ENV["REVALIDATION_SECRET"]
    send_marketing = marketing_base_url.present? && marketing_secret.present?

    unless send_marketing
      Rails.logger.warn("TranslationInvalidationJob: marketing revalidation disabled (MARKETING_REVALIDATION_URL or REVALIDATION_SECRET missing)")
    end

    event_ids = InvalidationEvent.pending
      .where("marketing_attempts < ?", MAX_ATTEMPTS)
      .order(created_at: :asc)
      .limit(BATCH_SIZE)
      .lock("FOR UPDATE SKIP LOCKED")
      .pluck(:id)

    return if event_ids.empty?

    events = InvalidationEvent.where(id: event_ids)

    events.each do |event|
      next unless event.due_for_retry?

      Rails.cache.delete(Translatable.translation_cache_key(event.locale))

      marketing_delivered = false

      if send_marketing
        begin
          revalidation_url = "#{marketing_base_url.chomp("/")}/api/revalidate?locale=#{CGI.escape(event.locale)}"
          uri = URI(revalidation_url)
          response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 10) do |http|
            req = Net::HTTP::Post.new(uri)
            req["x-revalidation-secret"] = marketing_secret
            http.request(req)
          end
          marketing_delivered = response.is_a?(Net::HTTPSuccess)

          unless marketing_delivered
            Rails.logger.warn("TranslationInvalidationJob: marketing revalidation failed for event #{event.id}, locale=#{event.locale}, status=#{response.code}")
          end
        rescue StandardError => e
          Rails.logger.warn("TranslationInvalidationJob: marketing revalidation errored for event #{event.id}, locale=#{event.locale}: #{e.message}")
        end
      else
        marketing_delivered = true
      end

      if marketing_delivered
        event.update!(
          marketing_delivered_at: Time.current,
          delivered_at: Time.current
        )
      else
        event.increment!(:marketing_attempts)
        event.increment!(:attempts)
      end
    end
  end
end
