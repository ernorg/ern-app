# frozen_string_literal: true

require "test_helper"

class Admin::ConfigsControllerTest < ActionDispatch::IntegrationTest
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
    @config = configs(:referral_percentage_10)
  end

  def teardown
    OmniAuth.config.test_mode = false
    OmniAuth.config.mock_auth[:google_oauth2] = nil
  end

  # -- Admin access (should succeed) --

  test "admin can access configs index" do
    sign_in_as(@admin)

    get "/admin/configs"

    assert_response :success
  end

  test "admin can access config show" do
    sign_in_as(@admin)

    get "/admin/configs/#{@config.id}"

    assert_response :success
  end

  # -- Member access (should be denied) --

  test "member is denied access to configs index" do
    sign_in_as(@member)

    get "/admin/configs"

    assert_redirected_to admin_stats_path
    assert_equal I18n.t("errors.authorization.not_authorized.alert"), flash[:alert]
  end

  test "member is denied access to config show" do
    sign_in_as(@member)

    get "/admin/configs/#{@config.id}"

    assert_redirected_to admin_stats_path
    assert_equal I18n.t("errors.authorization.not_authorized.alert"), flash[:alert]
  end

  test "member is denied access to config update" do
    sign_in_as(@member)

    patch "/admin/configs/#{@config.id}", params: { config: { value: "9999" } }

    assert_redirected_to admin_stats_path
  end

  test "member is denied access to config destroy" do
    sign_in_as(@member)

    delete "/admin/configs/#{@config.id}"

    assert_redirected_to admin_stats_path
  end

  # -- Unauthenticated access --

  test "unauthenticated user is redirected to login" do
    get "/admin/configs"

    assert_redirected_to admin_login_path
  end
end
