# frozen_string_literal: true

module Authenticatable
  extend ActiveSupport::Concern

  included do
    include Pundit::Authorization

    before_action :authenticate_user!
    before_action :authorize_admin_action!

    rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized
  end

  private

  def authenticate_user!
    if session[:user_email].blank? || current_user.blank? || !current_user.has_any_role?
      redirect_to admin_login_path
    end
  end

  def authorize_admin_action!
    policy_name = controller_name.classify.underscore.to_sym
    record = begin
      "Admin::#{policy_name.to_s.classify}Policy".constantize
      [:admin, resolve_policy_record(policy_name)]
    rescue NameError
      :admin
    end
    authorize record, "#{action_name}?"
  end

  def resolve_policy_record(policy_name)
    return policy_name unless params[:id].present?

    model_class = policy_name.to_s.classify.safe_constantize
    return policy_name unless model_class&.respond_to?(:find_by)

    model_class.find_by(id: params[:id]) || policy_name
  end

  def pundit_user
    current_user
  end

  def user_not_authorized
    respond_to do |format|
      format.html do
        flash[:alert] = t("errors.authorization.not_authorized.alert")
        redirect_back(fallback_location: admin_stats_path)
      end
      format.json { render json: { error: t("errors.authorization.not_authorized.json") }, status: :forbidden }
    end
  end
end
