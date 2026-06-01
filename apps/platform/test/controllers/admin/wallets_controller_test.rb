# frozen_string_literal: true

require "test_helper"

class Admin::WalletsControllerTest < ActionDispatch::IntegrationTest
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
    @wallet = wallets(:referrer)
  end

  def teardown
    OmniAuth.config.test_mode = false
    OmniAuth.config.mock_auth[:google_oauth2] = nil
  end

  # -- Index access (both roles) --

  test "admin can access wallets index" do
    sign_in_as(@admin)

    get "/admin/wallets"

    assert_response :success
  end

  test "member can access wallets index" do
    sign_in_as(@member)

    get "/admin/wallets"

    assert_response :success
  end

  # -- Show access (both roles) --

  test "admin can access wallet show" do
    sign_in_as(@admin)

    get "/admin/wallets/#{@wallet.id}"

    assert_response :success
  end

  test "member can access wallet show" do
    sign_in_as(@member)

    get "/admin/wallets/#{@wallet.id}"

    assert_response :success
  end

  # -- PII redaction --

  test "admin sees last_ip in wallet show" do
    sign_in_as(@admin)

    get "/admin/wallets/#{@wallet.id}"

    assert_response :success
    assert_includes response.body, @wallet.last_ip
  end

  test "member does not see last_ip in wallet show" do
    sign_in_as(@member)

    get "/admin/wallets/#{@wallet.id}"

    assert_response :success
    refute_includes response.body, @wallet.last_ip
  end

  # -- Unauthenticated access --

  test "unauthenticated user is redirected to login" do
    get "/admin/wallets"

    assert_redirected_to admin_login_path
  end
end
