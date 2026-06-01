# frozen_string_literal: true

class Admin::ConfigsController < Admin::BaseController
  before_action :set_paper_trail_whodunnit

  def index
    configs = Config.order(:tag, :name)

    render inertia: "admin/configs", props: {
      configs: configs.as_json(only: [ :id, :name, :value, :description, :tag, :possible_values, :created_at, :updated_at ])
    }
  end

  def show
    config = Config.find(params[:id])
    versions = config.versions.order(created_at: :asc).map do |version|
      changes = version.object_changes ? YAML.safe_load(version.object_changes, permitted_classes: [ ActiveSupport::TimeWithZone, ActiveSupport::TimeZone, Time, Date, DateTime, Symbol ], aliases: true) : nil
      user = version.whodunnit.present? ? User.find_by(email: version.whodunnit) : nil
      {
        id: version.id,
        event: version.event,
        whodunnit: version.whodunnit,
        whodunnit_user_id: user&.id,
        object_changes: changes&.to_json,
        created_at: version.created_at
      }
    end

    render inertia: "admin/config", props: {
      config: config.as_json(only: [ :id, :name, :value, :description, :tag, :possible_values, :created_at, :updated_at ]),
      versions:
    }
  end

  def update
    config = Config.find(params[:id])
    params_hash = config_params
    # Normalize empty arrays to nil
    params_hash[:possible_values] = nil if params_hash[:possible_values].blank?
    params_hash[:tag] = nil if params_hash[:tag].blank?

    if config.update(params_hash)
      redirect_to admin_config_path(config), notice: "Config updated successfully"
    else
      redirect_to admin_config_path(config), alert: config.errors.full_messages.join(", ")
    end
  end

  def destroy
    config = Config.find(params[:id])
    config.destroy!

    redirect_to "/admin/configs", notice: "Config deleted successfully"
  end

  private

  def config_params
    params.require(:config).permit(:value, :tag, possible_values: [])
  end

  def set_paper_trail_whodunnit
    PaperTrail.request.whodunnit = current_user&.email
  end
end
