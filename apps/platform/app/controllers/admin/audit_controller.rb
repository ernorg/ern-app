# frozen_string_literal: true

class Admin::AuditController < Admin::BaseController
  def index
    versions = PaperTrail::Version.order(created_at: :desc)
    versions = versions.where(item_type: params[:item_type]) if params[:item_type].present?
    versions = versions.where(item_id: params[:item_id]) if params[:item_id].present?
    versions = versions.paginate(page: params[:page], per_page: PER_PAGE)

    render inertia: "admin/audit", props: {
      versions: versions.map { |version| serialize_version(version) },
      pagination: pagination_props(versions),
      filters: {
        item_type: params[:item_type],
        item_id: params[:item_id]
      },
      item_types: PaperTrail::Version.distinct.pluck(:item_type).sort
    }
  end

  private

  def serialize_version(version)
    user = version.whodunnit.present? ? User.find_by(email: version.whodunnit) : nil
    changes = version.object_changes ? YAML.safe_load(version.object_changes, permitted_classes: [ ActiveSupport::TimeWithZone, ActiveSupport::TimeZone, Time, Date, DateTime, Symbol ], aliases: true) : nil

    {
      id: version.id,
      item_type: version.item_type,
      item_id: version.item_id,
      event: version.event,
      whodunnit: version.whodunnit,
      whodunnit_user_id: user&.id,
      object_changes: changes&.to_json,
      created_at: version.created_at
    }
  end
end
