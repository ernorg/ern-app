# frozen_string_literal: true

class AdminConstraint
  def matches?(request)
    return false unless request.session[:user_id] && request.session[:user_email].present?

    user = User.find_by(id: request.session[:user_id])
    user&.admin_role?
  end
end
