# frozen_string_literal: true

# Configure Mission Control Jobs authentication
# Override the default HTTP basic auth with user-based admin auth
Rails.application.config.after_initialize do
  MissionControl::Jobs::ApplicationController.class_eval do
    def authenticate_by_http_basic
      user = User.find_by(id: session[:user_id])
      return if user&.admin_role?
      redirect_to "/admin/login"
    end
  end
end
