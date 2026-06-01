# frozen_string_literal: true

class Admin::LoginController < InertiaController
  def index
    if session[:user_email].present? && session[:user_id].present?
      redirect_to "/admin"
      return
    end

    render inertia: "admin/login"
  end
end
