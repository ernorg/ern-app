# frozen_string_literal: true

class Api::CspReportsController < Api::BaseController
  # CSP reports are sent by browsers, not our frontend, so skip CSRF
  skip_before_action :verify_authenticity_token

  def create
    report = parse_csp_report

    if report.present?
      Rails.logger.warn "[CSP Violation] #{report.to_json}"
    end

    head :no_content
  end

  private

  def parse_csp_report
    body = request.body.read
    return nil if body.blank?

    data = JSON.parse(body)
    # CSP reports can come in different formats
    data["csp-report"] || data
  rescue JSON::ParserError => e
    Rails.logger.error "[CSP Report] Failed to parse: #{e.message}"
    nil
  end
end
