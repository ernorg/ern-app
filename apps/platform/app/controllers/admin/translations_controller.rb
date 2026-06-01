# frozen_string_literal: true

class Admin::TranslationsController < Admin::BaseController
  inertia_share can_edit: -> { current_user&.admin_role? || current_user&.copywriter_role? }

  def index
    result = Translations::BuildService.call(locale: params[:locale])

    respond_to do |format|
      format.html { render inertia: "admin/translations", props: { translations_data: result.data } }
      format.json { render json: { data: result.data } }
    end
  end

  def update
    changes = params.require(:changes).map do |c|
      { key: c[:key], locale: c[:locale], value: c[:value] }
    end

    result = Translations::UpsertService.call(changes:, updated_by: current_user.email)

    render json: {
      data: {
        updated: result.updated,
        locales: result.locales,
        translationTaskId: result.translation_task_id
      }.compact
    }
  end

  def destroy_key
    result = Translations::DeleteKeyService.call(key: params[:key])

    if result.failed?
      render json: { error: { code: "NOT_FOUND", message: result.error } }, status: :not_found
    else
      render json: { data: { key: result.key, deleted: result.deleted, locales: result.locales } }
    end
  end

  def translate
    messages = params.require(:messages).to_unsafe_h
    source_locale = params[:sourceLocale] || "en"
    target_locales = params[:targetLocales]

    result = Translations::TranslateService.call(
      messages:,
      source_locale:,
      target_locales:
    )

    render json: {
      data: {
        message: "Translation job queued",
        taskId: result.task_id,
        sourceLocale: result.source_locale,
        targetLocales: result.target_locales,
        keyCount: result.key_count
      }
    }, status: :accepted
  end

  def translate_status
    client = TriggerDev::Client.new
    run = client.retrieve_run(params[:task_id])

    render json: { data: run }
  rescue TriggerDev::Client::Error => e
    render json: { error: { code: "NOT_FOUND", message: e.message } }, status: :not_found
  end
end
