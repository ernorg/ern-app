# frozen_string_literal: true

require "test_helper"

class Admin::UsersControllerTest < ActionDispatch::IntegrationTest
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

  # -- Admin access --

  test "admin can access team index" do
    sign_in_as(@admin)

    get "/admin/team"

    assert_response :success
  end

  test "admin can access team show" do
    sign_in_as(@admin)

    get "/admin/team/#{@member.id}"

    assert_response :success
  end

  # -- Member access --

  test "member is denied access to team index" do
    sign_in_as(@member)

    get "/admin/team"

    assert_redirected_to admin_stats_path
    assert_equal I18n.t("errors.authorization.not_authorized.alert"), flash[:alert]
  end

  test "member can view own profile" do
    sign_in_as(@member)

    get "/admin/team/#{@member.id}"

    assert_response :success
  end

  test "member is denied access to other user profile" do
    sign_in_as(@member)

    get "/admin/team/#{@admin.id}"

    assert_redirected_to admin_stats_path
    assert_equal I18n.t("errors.authorization.not_authorized.alert"), flash[:alert]
  end

  test "member is denied access to add_role" do
    sign_in_as(@member)

    assert_no_changes -> { @member.reload.roles.pluck(:name).sort } do
      post "/admin/team/#{@member.id}/add_role", params: { role: "admin" }
    end

    assert_redirected_to admin_stats_path
  end

  test "member is denied access to remove_role" do
    sign_in_as(@member)

    assert_no_changes -> { @member.reload.roles.pluck(:name).sort } do
      delete "/admin/team/#{@member.id}/remove_role", params: { role: "member" }
    end

    assert_redirected_to admin_stats_path
  end

  # -- Unauthenticated access --

  test "unauthenticated user is redirected to login" do
    get "/admin/team"

    assert_redirected_to admin_login_path
  end
end
