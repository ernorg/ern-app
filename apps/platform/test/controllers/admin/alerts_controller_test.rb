# frozen_string_literal: true

require "test_helper"

class Admin::AlertsControllerTest < ActionDispatch::IntegrationTest
  def sign_in_as(user)
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: user.id.to_s,
      info: { email: user.email, name: user.name }
    )
    get "/auth/google_oauth2/callback"
  end

  def setup
    OmniAuth.config.test_mode = true
    @admin = users(:admin_user)
    @member = users(:member_user)
  end

  def teardown
    OmniAuth.config.test_mode = false
    OmniAuth.config.mock_auth[:google_oauth2] = nil
  end

  test "admin can access alerts index" do
    sign_in_as(@admin)

    get "/admin/alerts"

    assert_response :success
  end

  test "member is denied access to alerts index" do
    sign_in_as(@member)

    get "/admin/alerts"

    assert_redirected_to admin_stats_path
    assert_equal I18n.t("errors.authorization.not_authorized.alert"), flash[:alert]
  end

  test "unauthenticated user is redirected to login" do
    get "/admin/alerts"

    assert_redirected_to admin_login_path
  end
end
