# frozen_string_literal: true

class Admin::UsersController < Admin::BaseController
  def index
    users = User.includes(:roles).order(created_at: :desc)

    if params[:search].present?
      search_term = ActiveRecord::Base.sanitize_sql_like(params[:search].strip).downcase
      users = users.where(
        "LOWER(email) LIKE ? OR LOWER(name) LIKE ?",
        "%#{search_term}%",
        "%#{search_term}%"
      )
    end

    render inertia: "admin/users", props: {
      users: users.map do |user|
        user.as_json(only: %i[id email name avatar_url last_sign_in_at created_at]).merge(
          roles: user.roles.map(&:name)
        )
      end,
      search: params[:search] || ""
    }
  end

  def show
    user = User.includes(:roles, :identities).find(params[:id])
    inertia_share(can_edit: true) if own_profile?(user)
    all_roles = Role.order(:name).pluck(:id, :name).map { |id, name| { id:, name: } }
    alert_deliveries = AlertDelivery
      .where(user_id: user.id)
      .includes(:contract_event)
      .order(created_at: :desc)
      .paginate(page: params[:deliveries_page], per_page: 10)

    identities = user.identities.each_with_object({}) do |identity, hash|
      hash[identity.provider] = identity.as_json(only: %i[uid name email avatar_url])
    end

    render inertia: "admin/user", props: {
      user: user.as_json(
        only: %i[
          id
          email
          name
          avatar_url
          last_ip
          last_sign_in_at
          created_at
          updated_at
          alert_subscriptions
          telegram_user_id
          telegram_username
          telegram_first_name
          telegram_synced_at
          wallet_address
          display_name
          linear_id
          linear_name
          github_login
        ]
      ).merge(roles: user.roles.map(&:name)),
      identities:,
      all_roles:,
      alert_subscription_options: User::ALERT_SUBSCRIPTION_OPTIONS,
      alert_deliveries: alert_deliveries.map do |delivery|
        delivery.as_json(
          only: %i[id alert_type channel status error_message delivered_at created_at]
        ).merge(
          contract_event: delivery.contract_event&.as_json(
            only: %i[id event_name transaction_hash block_number]
          )
        )
      end,
      alert_deliveries_pagination: pagination_props(alert_deliveries)
    }
  end

  def update_alert_subscriptions
    user = User.find(params[:id])
    return redirect_to("/admin/team/#{user.id}", alert: "You can only update your own alert subscriptions") unless own_profile?(user)

    subscriptions = Array(params[:alert_subscriptions]).filter_map { |value| value.to_s.presence }
    user.update!(alert_subscriptions: subscriptions)

    redirect_to "/admin/team/#{user.id}", notice: "Alert subscriptions updated"
  end

  def add_role
    user = User.find(params[:id])
    role_name = params[:role]

    if user.add_role(role_name)
      redirect_to "/admin/team/#{user.id}", notice: t("controllers.admin.users.add_role.success", role: role_name)
    else
      redirect_to "/admin/team/#{user.id}", alert: t("controllers.admin.users.add_role.failure")
    end
  end

  def remove_role
    user = User.find(params[:id])
    role_name = params[:role]

    if user.remove_role(role_name)
      redirect_to "/admin/team/#{user.id}", notice: t("controllers.admin.users.remove_role.success", role: role_name)
    else
      redirect_to "/admin/team/#{user.id}", alert: t("controllers.admin.users.remove_role.failure")
    end
  end

  private

  def own_profile?(user)
    current_user.present? && current_user.id == user.id
  end
end
