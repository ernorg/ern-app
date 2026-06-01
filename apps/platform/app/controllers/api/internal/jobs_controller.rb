# frozen_string_literal: true

# Internal API for CI/background job triggers and Trigger.dev callbacks.
# Authenticated via TOOLS_API_JOBS_SECRET Bearer token — no user session.
#
# - sync_translations: Called by CI when translation files change in a commit.
#   Upserts English source keys into the translations table, deletes removed
#   keys, and fans out to the translate-messages Trigger.dev task for the
#   remaining locales. Uses commitSha as the idempotency key prefix so re-runs
#   of the GitHub Action for the same SHA skip duplicate LLM translations.
#
# - translations_upsert: Called by Trigger.dev tasks (currently translate-messages)
#   to write translation results back into the platform DB. Invokes
#   Translations::UpsertService with auto_translate: false to avoid a loop.
class Api::Internal::JobsController < Api::BaseController
  skip_before_action :verify_authenticity_token
  before_action :verify_jobs_secret!

  def sync_translations
    keys = params[:keys]&.to_unsafe_h || {}
    deleted_keys = Array(params[:deletedKeys])
    commit_sha = params.require(:commitSha)
    branch = params[:branch]

    if keys.empty? && deleted_keys.empty?
      render json: { error: { code: "VALIDATION_ERROR", message: "At least one changed key or deleted key is required" } }, status: :bad_request
      return
    end

    changes = keys.map { |key, value| { key:, locale: "en", value: } }

    upsert_result = nil
    if changes.any?
      upsert_result = Translations::UpsertService.call(
        changes:,
        updated_by: "ci:sync-translations:#{commit_sha}",
        auto_translate: true,
        idempotency_prefix: commit_sha
      )
    end

    deleted_count = 0
    deleted_keys.each do |key|
      result = Translations::DeleteKeyService.call(key:)
      deleted_count += 1 if result.success?
    end

    Rails.logger.info(
      "sync_translations commit=#{commit_sha} branch=#{branch} " \
      "upserted=#{changes.size} deleted=#{deleted_count} " \
      "translate_task_ids=#{upsert_result&.translation_task_ids&.join(',')}"
    )

    render json: {
      data: {
        upserted: changes.size,
        deleted: deleted_count,
        locales: upsert_result&.locales || [],
        translationTaskId: upsert_result&.translation_task_id,
        translationTaskIds: upsert_result&.translation_task_ids || []
      }
    }
  end

  def translations_upsert
    raw_changes = Array(params[:changes])
    updated_by = params[:updatedBy].presence || "trigger:callback"

    changes = []
    errors = []

    raw_changes.each_with_index do |change, index|
      change_errors = []
      change_errors << "key is required" if change[:key].blank?
      change_errors << "locale is required" if change[:locale].blank?

      if change.key?(:value)
        change_errors << "value must be a string" unless change[:value].is_a?(String)
      else
        change_errors << "value is required"
      end

      if change[:locale].present? && Locales::SUPPORTED_LOCALE_CODES.exclude?(change[:locale].to_s)
        change_errors << "locale '#{change[:locale]}' is not supported"
      end

      if change_errors.any?
        errors << { index:, key: change[:key], locale: change[:locale], messages: change_errors }
      else
        changes << { key: change[:key], locale: change[:locale].to_s, value: change[:value] }
      end
    end

    if errors.any?
      render json: {
        error: {
          code: "VALIDATION_ERROR",
          message: "One or more changes are invalid",
          details: errors
        }
      }, status: :bad_request
      return
    end

    if changes.empty?
      render json: { data: { updated: 0, locales: [] } }
      return
    end

    result = Translations::UpsertService.call(
      changes:,
      updated_by:,
      auto_translate: false
    )

    render json: {
      data: {
        updated: result.updated,
        locales: result.locales
      }
    }
  end

  private

  def verify_jobs_secret!
    secret = ENV.fetch("TOOLS_API_JOBS_SECRET", nil)
    token = request.headers["Authorization"]&.sub(/\ABearer\s+/i, "")

    if secret.blank?
      render json: { error: "Jobs secret not configured" }, status: :internal_server_error
      return
    end

    unless token.present? && ActiveSupport::SecurityUtils.secure_compare(token, secret)
      render json: { error: "Unauthorized" }, status: :unauthorized
    end
  end
end
