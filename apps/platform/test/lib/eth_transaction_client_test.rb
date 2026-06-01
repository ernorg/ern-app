# frozen_string_literal: true

require "test_helper"

class EthTransactionClientTest < ActiveSupport::TestCase
  VALID_PRIVATE_KEY = "fake-private-key"

  test "harvest_v2 builds v2 calldata and sends transaction" do
    client = EthTransactionClient.new(private_key: VALID_PRIVATE_KEY, rpc_url: "http://localhost:8545")
    captured = nil

    client.define_singleton_method(:send_transaction) do |to:, data:, gas_limit: nil|
      captured = { to:, data:, gas_limit: }
      "0xabc"
    end

    tx_hash = client.harvest_v2(
      "0x1111111111111111111111111111111111111111",
      providers: ["0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],
      min_rate: 123,
      router: "0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
      swap_data: "0xdeadbeef"
    )

    assert_equal "0xabc", tx_hash
    assert_equal "0x1111111111111111111111111111111111111111", captured[:to]
    assert captured[:data].start_with?(EthTransactionClient::HARVEST_V2_SELECTOR)
  end

  test "call_contract decodes earned(address) result" do
    client = EthTransactionClient.new(private_key: nil, rpc_url: "http://localhost:8545")
    fake_rpc = Struct.new(:response) do
      def call(_method, _params)
        response
      end
    end.new({ "result" => "0x#{(5000).to_s(16).rjust(64, '0')}" })

    client.define_singleton_method(:rpc_client) { fake_rpc }
    result = client.call_contract(
      "0x1111111111111111111111111111111111111111",
      "earned(address)",
      "0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    )
    assert_equal "5000", result
  end

  test "call_contract decodes getProviders() address array" do
    client = EthTransactionClient.new(private_key: nil, rpc_url: "http://localhost:8545")
    address_one = "0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    address_two = "0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    fake_result = "0x" +
      "0000000000000000000000000000000000000000000000000000000000000020" + # offset
      "0000000000000000000000000000000000000000000000000000000000000002" + # length
      address_one.delete_prefix("0x").rjust(64, "0") +
      address_two.delete_prefix("0x").rjust(64, "0")
    fake_rpc = Struct.new(:response) do
      def call(_method, _params)
        response
      end
    end.new({ "result" => fake_result })

    client.define_singleton_method(:rpc_client) { fake_rpc }
    result = client.call_contract(
      "0x1111111111111111111111111111111111111111",
      "getProviders()"
    )
    assert_equal [address_one, address_two], result
  end
end
