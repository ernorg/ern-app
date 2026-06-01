# frozen_string_literal: true

class Admin::AlertsController < Admin::BaseController
  def index
    deliveries = AlertDelivery
      .includes(:user, :contract_event)
      .order(created_at: :desc)
      .paginate(page: params[:page], per_page: PER_PAGE)

    set_page_meta(
      title: "Admin Alerts",
      description: "View alert delivery status and history."
    )

    render inertia: "admin/alerts", props: {
      alert_deliveries: deliveries.map do |delivery|
        delivery.as_json(
          only: %i[id alert_type channel status error_message delivered_at created_at telegram_chat_id]
        ).merge(
          user: delivery.user&.as_json(only: %i[id email name]),
          contract_event: delivery.contract_event&.as_json(only: %i[id transaction_hash])
        )
      end,
      pagination: pagination_props(deliveries)
    }
  end
end
