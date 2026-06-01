# frozen_string_literal: true

class Api::Webhooks::CmsController < Api::BaseController
  skip_before_action :verify_authenticity_token
  before_action :verify_webhook_secret!

  FIELD_MAPPINGS = {
    "blog-posts" => %w[title excerpt content meta.title meta.description],
    "legal-docs" => %w[title summary content meta.title meta.description],
    "pages" => %w[title meta.title meta.description],
    "blog-categories" => %w[name description],
    "media" => %w[alt]
  }.freeze

  DRAFT_COLLECTIONS = %w[blog-posts pages legal-docs].freeze
  DEFAULT_FIELDS = %w[title description content excerpt seoTitle seoDescription].freeze

  def content_updated
    payload = parse_payload!
    return unless payload

    entry = payload[:entry]
    locale = entry[:locale] || Locales::DEFAULT_LOCALE

    if locale != Locales::DEFAULT_LOCALE
      render json: { data: { message: "Skipped: Not English locale content", locale: } }
      return
    end

    content = extract_translatable_content(entry, payload[:translatableFields])
    if content.empty?
      render json: { data: { message: "Skipped: No translatable content found" } }
      return
    end

    target_locales = Locales::NON_DEFAULT_LOCALE_CODES
    cms_webhook_url = ENV["CMS_TRANSLATION_UPDATE_URL"]
    if cms_webhook_url.blank?
      render json: { error: "CMS_TRANSLATION_UPDATE_URL is not configured" }, status: :internal_server_error
      return
    end

    client = TriggerDev::Client.new
    result = client.trigger_task("translate-content", {
      collection: payload[:model],
      documentId: entry[:id].to_s,
      fields: content.keys,
      sourceLocale: Locales::DEFAULT_LOCALE,
      targetLocales: target_locales,
      content:,
      cmsWebhookUrl: cms_webhook_url
    })

    render json: {
      data: {
        message: "Translation job queued",
        taskId: result["id"],
        collection: payload[:model],
        documentId: entry[:id].to_s,
        fieldsToTranslate: content.keys,
        targetLocales: target_locales
      }
    }, status: :accepted
  end

  def backfill_translations
    collection = FIELD_MAPPINGS.keys.find { _1 == params.require(:collection) }
    limit = (params[:limit] || 50).to_i.clamp(1, 100)

    unless collection
      render json: { error: { code: "VALIDATION_ERROR", message: "Invalid collection" } }, status: :bad_request
      return
    end

    cms_webhook_url = ENV.fetch("CMS_TRANSLATION_UPDATE_URL") do
      render json: { error: "CMS_TRANSLATION_UPDATE_URL is not configured" }, status: :internal_server_error
      return
    end

    cms_base_url = cms_webhook_url.sub(%r{/api/webhooks/translations$}, "")
    fetch_url = "#{cms_base_url}/api/#{collection}?locale=#{Locales::DEFAULT_LOCALE}&limit=#{limit}&depth=0"
    fetch_url += "&where[_status][equals]=published" if DRAFT_COLLECTIONS.include?(collection)

    uri = URI(fetch_url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = 5
    http.read_timeout = 10
    response = http.request(Net::HTTP::Get.new(uri))
    unless response.is_a?(Net::HTTPSuccess)
      render json: { error: "CMS API returned #{response.code}" }, status: :bad_gateway
      return
    end

    docs = JSON.parse(response.body)["docs"] || []
    fields = FIELD_MAPPINGS[collection] || []
    target_locales = Locales::NON_DEFAULT_LOCALE_CODES
    client = TriggerDev::Client.new
    queued = []

    docs.each do |doc|
      doc_id = doc["id"]&.to_s
      next if doc_id.blank?

      content = extract_translatable_content(doc.symbolize_keys, fields)
      next if content.empty?

      result = client.trigger_task("translate-content", {
        collection:,
        documentId: doc_id,
        fields: content.keys,
        sourceLocale: Locales::DEFAULT_LOCALE,
        targetLocales: target_locales,
        content:,
        cmsWebhookUrl: cms_webhook_url
      })

      queued << { documentId: doc_id, taskId: result["id"] }
    end

    render json: {
      data: {
        message: "Backfill queued for #{queued.size} document(s)",
        collection:,
        totalFetched: docs.size,
        queued:
      }
    }, status: :accepted
  end

  def translate
    client = TriggerDev::Client.new
    payload = params.permit(:collection, :documentId, :sourceLocale, fields: [], targetLocales: [], content: {}).to_h
    payload[:cmsWebhookUrl] = ENV.fetch("CMS_TRANSLATION_UPDATE_URL")

    result = client.trigger_task("translate-content", payload)

    render json: {
      data: {
        message: "Translation job queued",
        taskId: result["id"],
        collection: payload[:collection],
        documentId: payload[:documentId]
      }
    }, status: :accepted
  end

  private

  def verify_webhook_secret!
    secret = ENV.fetch("TOOLS_API_WEBHOOK_SECRET", nil)
    token = request.headers["Authorization"]&.sub(/\ABearer\s+/i, "")

    if secret.blank?
      render json: { error: "Webhook secret not configured" }, status: :internal_server_error
      return
    end

    unless token.present? && ActiveSupport::SecurityUtils.secure_compare(token, secret)
      render json: { error: "Unauthorized" }, status: :unauthorized
    end
  end

  def parse_payload!
    event = params[:event]
    model = params[:model]
    entry = params[:entry]&.to_unsafe_h&.symbolize_keys

    unless event.present? && model.present? && entry.present?
      render json: { error: { code: "VALIDATION_ERROR", message: "Invalid webhook payload" } }, status: :bad_request
      return nil
    end

    { event:, model:, entry:, translatableFields: params[:translatableFields] }
  end

  def extract_translatable_content(entry, fields = nil)
    target_fields = fields.presence || DEFAULT_FIELDS
    content = {}

    target_fields.each do |field|
      value = get_nested_value(entry, field)
      if value.is_a?(String) && value.strip.present?
        content[field] = value
      elsif lexical_content?(value)
        content[field] = value
      end
    end

    content
  end

  def get_nested_value(obj, path)
    path.to_s.split(".").reduce(obj) do |current, part|
      current.is_a?(Hash) ? (current[part.to_sym] || current[part]) : nil
    end
  end

  def lexical_content?(value)
    value.is_a?(Hash) && value[:root].is_a?(Hash) && value.dig(:root, :type).present?
  end
end
