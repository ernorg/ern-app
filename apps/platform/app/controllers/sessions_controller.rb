# frozen_string_literal: true

class SessionsController < ApplicationController
  ALLOWED_DOMAIN = "ern.app"
  LINK_PROVIDERS = %w[github linear].freeze

  def create
    auth = request.env["omniauth.auth"]
    unless auth.present?
      redirect_to admin_login_path, alert: "Authentication failed. Please try again."
      return
    end
    provider = auth["provider"]

    if LINK_PROVIDERS.include?(provider)
      return redirect_to admin_login_path, alert: "Can't Login with that provider." unless current_user

      link_account(current_user, auth)
      return
    end

    email = extract_email(auth)

    unless email.present? && email.end_with?("@#{ALLOWED_DOMAIN}")
      redirect_to admin_login_path, alert: "Only @#{ALLOWED_DOMAIN} emails are allowed."
      return
    end

    if blocked_login_email?(email)
      redirect_to admin_login_path, alert: "This account is not allowed to sign in."
      return
    end

    user = find_or_create_user(email)
    update_user_profile(user, auth)
    upsert_identity(user, auth)
    start_session(user, email)

    redirect_to "/admin"
  end

  def destroy
    reset_session
    # Inertia handles non-GET redirects best with 303,
    # avoiding 409 Location responses for simple logout.
    redirect_to admin_login_path, status: :see_other
  end

  def failure
    redirect_to admin_login_path, alert: "Authentication failed. Please try again."
  end

  private

  def extract_email(auth)
    auth&.dig("info", "email")&.downcase&.strip
  end

  def blocked_login_email?(email)
    blocked_login_emails.include?(email)
  end

  def blocked_login_emails
    ENV.fetch("BLOCKED_LOGIN_EMAILS", "")
      .split(",")
      .map { |value| value.downcase.strip }
      .reject(&:blank?)
  end

  def find_or_create_user(email)
    user = User.find_or_initialize_by(email:)

    if user.new_record?
      user.save!
      user.add_role(Role::MEMBER)
    end

    user
  end

  def update_user_profile(user, auth)
    info = auth&.dig("info") || {}

    user.update!(
      name: info["name"],
      avatar_url: info["image"],
      last_sign_in_at: Time.current,
      last_ip: request.remote_ip
    )
  end

  def upsert_identity(user, auth)
    info = auth&.dig("info") || {}
    credentials = auth&.dig("credentials") || {}

    identity = user.identities.find_or_initialize_by(provider: auth["provider"])
    identity.update!(
      uid: auth["uid"],
      email: info["email"]&.downcase&.strip,
      name: info["name"],
      avatar_url: info["image"],
      access_token: credentials["token"],
      refresh_token: credentials["refresh_token"].presence || identity.refresh_token,
      token_expires_at: credentials["expires_at"].present? ? Time.at(credentials["expires_at"]) : identity.token_expires_at
    )
  end

  def link_account(user, auth)
    upsert_identity(user, auth)
    populate_profile_from_provider(user, auth)
    redirect_to admin_user_path(user), notice: "#{auth["provider"].titleize} account linked."
  end

  def populate_profile_from_provider(user, auth)
    provider = auth["provider"]
    info = auth&.dig("info") || {}
    extra = auth&.dig("extra", "raw_info") || {}

    case provider
    when "linear"
      user.update!(
        linear_id: extra["id"] || auth["uid"],
        linear_name: info["name"] || extra["displayName"]
      )
    when "github"
      user.update!(
        github_login: info["nickname"] || extra["login"],
        display_name: user.display_name || info["name"]
      )
    end
  end

  def start_session(user, email)
    reset_session
    session[:user_id] = user.id
    session[:user_email] = email
  end
end
