# frozen_string_literal: true

require "test_helper"

class Admin::ContractsControllerTest < ActionDispatch::IntegrationTest
  fixtures :contracts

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

  test "admin with deployer role can create inactive v2 contract" do
    sign_in_as(@admin)

    tx_hash = "0x#{'a' * 64}"
    deployer = "0x1111111111111111111111111111111111111111"
    deployed_address = "0x2222222222222222222222222222222222222222"
    rpc_client = fake_rpc_client(
      tx_hash:,
      deployer:,
      deployed_address:,
      block_number_hex: "0x64"
    )

    EthRpcClient.singleton_class.alias_method :__original_new_for_test, :new
    begin
      EthRpcClient.singleton_class.define_method(:new) { |_rpc_url = nil| rpc_client }
      assert_difference "Contract.count", 1 do
        post "/admin/contracts", params: {
          contract: {
            name: "ernWizardUSDCV2",
            address: deployed_address,
            underlying_asset: "USDC",
            counterparty_asset: "BTC",
            decimals: 6,
            deployment_tx_hash: tx_hash,
            deployed_by: deployer
          }
        }
      end
    ensure
      EthRpcClient.singleton_class.alias_method :new, :__original_new_for_test
      EthRpcClient.singleton_class.remove_method :__original_new_for_test
    end

    created = Contract.find_by!(name: "ernWizardUSDCV2")
    assert_equal deployed_address, created.address
    assert_equal 2, created.contract_version
    assert_equal false, created.active
    assert_equal 100, created.start_block
  end

  test "admin without deployer role is denied create" do
    admin_only = User.create!(email: "admin-only@ern.app", name: "Admin Only")
    admin_only.add_role(Role::ADMIN)
    sign_in_as(admin_only)

    assert_no_difference "Contract.count" do
      post "/admin/contracts", params: {
        contract: {
          name: "ernDeniedV2",
          address: "0x3333333333333333333333333333333333333333",
          underlying_asset: "USDC",
          decimals: 6,
          deployment_tx_hash: "0x#{'b' * 64}",
          deployed_by: "0x1111111111111111111111111111111111111111"
        }
      }
    end

    assert_redirected_to admin_stats_path
    assert_equal I18n.t("errors.authorization.not_authorized.alert"), flash[:alert]
  end

  test "member is denied create" do
    sign_in_as(@member)

    assert_no_difference "Contract.count" do
      post "/admin/contracts", params: {
        contract: {
          name: "ernDeniedMemberV2",
          address: "0x4444444444444444444444444444444444444444",
          underlying_asset: "USDT",
          decimals: 6,
          deployment_tx_hash: "0x#{'c' * 64}",
          deployed_by: "0x1111111111111111111111111111111111111111"
        }
      }
    end

    assert_redirected_to admin_stats_path
    assert_equal I18n.t("errors.authorization.not_authorized.alert"), flash[:alert]
  end

  test "admin can activate inactive contract" do
    sign_in_as(@admin)
    contract = contracts(:inactive_contract)
    assert_equal false, contract.active

    patch "/admin/contracts/#{contract.id}/activate"

    assert_redirected_to admin_contract_path(contract)
    assert_equal true, contract.reload.active
  end

  private

  def fake_rpc_client(tx_hash:, deployer:, deployed_address:, block_number_hex:)
    Object.new.tap do |client|
      client.define_singleton_method(:call) do |method, params|
        case method
        when "eth_getTransactionByHash"
          {
            "result" => {
              "hash" => params.first,
              "from" => deployer,
              "to" => nil
            }
          }
        when "eth_getTransactionReceipt"
          {
            "result" => {
              "transactionHash" => tx_hash,
              "status" => "0x1",
              "contractAddress" => deployed_address,
              "blockNumber" => block_number_hex
            }
          }
        else
          raise "Unexpected RPC method: #{method}"
        end
      end
    end
  end
end
