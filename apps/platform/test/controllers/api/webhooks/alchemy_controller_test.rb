# frozen_string_literal: true

require "test_helper"

class Api::Webhooks::AlchemyControllerTest < ActionDispatch::IntegrationTest
  SIGNING_KEY = "test_webhook_signing_key_abc123"

  def setup
    @contract = contracts(:usdc_contract)
    ENV["ALCHEMY_WEBHOOK_SIGNING_KEY"] = SIGNING_KEY
  end

  def teardown
    ENV["ALCHEMY_WEBHOOK_SIGNING_KEY"] = nil
  end

  # --- Signature verification ---

  test "rejects request when ALCHEMY_WEBHOOK_SIGNING_KEY is not configured" do
    ENV["ALCHEMY_WEBHOOK_SIGNING_KEY"] = nil

    post api_webhooks_alchemy_path,
      params: alchemy_payload.to_json,
      headers: { "Content-Type" => "application/json", "x-alchemy-signature" => "anything" }

    assert_response :internal_server_error
  end

  test "rejects request without x-alchemy-signature header" do
    post api_webhooks_alchemy_path,
      params: alchemy_payload.to_json,
      headers: { "Content-Type" => "application/json" }

    assert_response :unauthorized
  end

  test "rejects request with invalid signature" do
    post api_webhooks_alchemy_path,
      params: alchemy_payload.to_json,
      headers: { "Content-Type" => "application/json", "x-alchemy-signature" => "invalid_signature" }

    assert_response :unauthorized
  end

  test "accepts request with valid signature" do
    body = alchemy_payload.to_json

    post api_webhooks_alchemy_path,
      params: body,
      headers: signed_headers(body)

    assert_response :ok
  end

  # --- Event storage ---

  test "stores contract events from webhook payload" do
    body = alchemy_payload.to_json

    assert_difference "ContractEvent.count", 2 do
      post api_webhooks_alchemy_path,
        params: body,
        headers: signed_headers(body)
    end

    assert_response :ok
  end

  test "stores event with correct attributes from webhook" do
    body = alchemy_payload.to_json

    post api_webhooks_alchemy_path,
      params: body,
      headers: signed_headers(body)

    event = ContractEvent.find_by(
      transaction_hash: "0x3db02c98d8d3ffb9c5fb28db5f07cd24507271c695adcd4b00557b3675370cb2",
      log_index: 258
    )

    assert_not_nil event
    assert_equal "Transfer", event.event_name
    assert_equal "0x4dfb98a954d3aa94b0a927c8607ba5841633dd840f31fa347c4c18eeef93b726", event.block_hash
    assert_equal 24_469_603, event.block_number
    assert_equal @contract.address, event.contract_address
    assert_not_nil event.block_timestamp
    assert_not_nil event.args
  end

  test "stores Deposit event with decoded args" do
    body = alchemy_payload.to_json

    post api_webhooks_alchemy_path,
      params: body,
      headers: signed_headers(body)

    event = ContractEvent.find_by(
      transaction_hash: "0x3db02c98d8d3ffb9c5fb28db5f07cd24507271c695adcd4b00557b3675370cb2",
      log_index: 259
    )

    assert_not_nil event
    assert_equal "Deposit", event.event_name
    assert_equal "0xf461f0dc8c9c9c9fe9546584348cfd4a79bdefbe", event.args["user"]
    assert_equal "100000000", event.args["amount"]
  end

  test "marks stored events as processed" do
    body = alchemy_payload.to_json

    post api_webhooks_alchemy_path,
      params: body,
      headers: signed_headers(body)

    assert_response :ok

    events = ContractEvent.where(
      transaction_hash: "0x3db02c98d8d3ffb9c5fb28db5f07cd24507271c695adcd4b00557b3675370cb2"
    )

    assert events.all? { |e| e.processed_at.present? }
  end

  # --- Contract filtering ---

  test "ignores logs from untracked contract addresses" do
    body = alchemy_payload(contract_address: "0xdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef").to_json

    assert_no_difference "ContractEvent.count" do
      post api_webhooks_alchemy_path,
        params: body,
        headers: signed_headers(body)
    end

    assert_response :ok
  end

  test "handles payload with no logs" do
    payload = alchemy_payload
    payload["event"]["data"]["block"]["logs"] = []
    body = payload.to_json

    assert_no_difference "ContractEvent.count" do
      post api_webhooks_alchemy_path,
        params: body,
        headers: signed_headers(body)
    end

    assert_response :ok
  end

  # --- Idempotency ---

  test "is idempotent — does not duplicate events on retry" do
    body = alchemy_payload.to_json
    headers = signed_headers(body)

    assert_difference "ContractEvent.count", 2 do
      post api_webhooks_alchemy_path, params: body, headers: headers
    end

    assert_no_difference "ContractEvent.count" do
      post api_webhooks_alchemy_path, params: body, headers: headers
    end

    assert_response :ok
  end

  # --- Malformed payloads ---

  test "returns bad request for invalid JSON" do
    body = "not valid json"

    post api_webhooks_alchemy_path,
      params: body,
      headers: signed_headers(body)

    assert_response :bad_request
  end

  test "handles payload with missing event.data.block gracefully" do
    payload = { "webhookId" => "wh_test", "event" => { "data" => {} } }
    body = payload.to_json

    assert_no_difference "ContractEvent.count" do
      post api_webhooks_alchemy_path,
        params: body,
        headers: signed_headers(body)
    end

    assert_response :ok
  end

  # --- Timestamp handling ---

  test "decodes block timestamp from integer" do
    body = alchemy_payload.to_json

    post api_webhooks_alchemy_path,
      params: body,
      headers: signed_headers(body)

    event = ContractEvent.find_by(
      transaction_hash: "0x3db02c98d8d3ffb9c5fb28db5f07cd24507271c695adcd4b00557b3675370cb2",
      log_index: 258
    )

    assert_not_nil event.block_timestamp
    assert_equal Time.at(1_771_247_579).utc, event.block_timestamp
  end

  private

  def signed_headers(body)
    signature = OpenSSL::HMAC.hexdigest("SHA256", SIGNING_KEY, body)
    { "Content-Type" => "application/json", "x-alchemy-signature" => signature }
  end

  def alchemy_payload(contract_address: nil)
    address = contract_address || @contract.address

    {
      "webhookId" => "wh_8b72mod1y9lzl3r2",
      "id" => "whevt_060gfggi6fieqrc1",
      "createdAt" => "2026-02-16T13:13:03.945Z",
      "type" => "GRAPHQL",
      "event" => {
        "data" => {
          "block" => {
            "hash" => "0x4dfb98a954d3aa94b0a927c8607ba5841633dd840f31fa347c4c18eeef93b726",
            "number" => 24_469_603,
            "timestamp" => 1_771_247_579,
            "logs" => [
              {
                "data" => "0x0000000000000000000000000000000000000000000000000000000005f5e100",
                "topics" => [
                  "0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef",
                  "0x0000000000000000000000000000000000000000000000000000000000000000",
                  "0x000000000000000000000000f461f0dc8c9c9c9fe9546584348cfd4a79bdefbe"
                ],
                "index" => 258,
                "account" => {
                  "address" => address
                },
                "transaction" => {
                  "hash" => "0x3db02c98d8d3ffb9c5fb28db5f07cd24507271c695adcd4b00557b3675370cb2",
                  "nonce" => 16,
                  "index" => 119,
                  "from" => { "address" => "0xf461f0dc8c9c9c9fe9546584348cfd4a79bdefbe" },
                  "to" => { "address" => address },
                  "value" => "0x0",
                  "gasPrice" => "0x6873627",
                  "maxFeePerGas" => "0x87fe740",
                  "maxPriorityFeePerGas" => "0x1452a30",
                  "gas" => 353_751,
                  "status" => 1,
                  "gasUsed" => 210_830,
                  "cumulativeGasUsed" => 10_625_060,
                  "effectiveGasPrice" => "0x6873627",
                  "createdContract" => nil
                }
              },
              {
                "data" => "0x0000000000000000000000000000000000000000000000000000000005f5e100",
                "topics" => [
                  "0xe1fffcc4923d04b559f4d29a8bfc6cda04eb5b0d3c460751c2402c5c5cc9109c",
                  "0x000000000000000000000000f461f0dc8c9c9c9fe9546584348cfd4a79bdefbe"
                ],
                "index" => 259,
                "account" => {
                  "address" => address
                },
                "transaction" => {
                  "hash" => "0x3db02c98d8d3ffb9c5fb28db5f07cd24507271c695adcd4b00557b3675370cb2",
                  "nonce" => 16,
                  "index" => 119,
                  "from" => { "address" => "0xf461f0dc8c9c9c9fe9546584348cfd4a79bdefbe" },
                  "to" => { "address" => address },
                  "value" => "0x0",
                  "gasPrice" => "0x6873627",
                  "maxFeePerGas" => "0x87fe740",
                  "maxPriorityFeePerGas" => "0x1452a30",
                  "gas" => 353_751,
                  "status" => 1,
                  "gasUsed" => 210_830,
                  "cumulativeGasUsed" => 10_625_060,
                  "effectiveGasPrice" => "0x6873627",
                  "createdContract" => nil
                }
              }
            ]
          }
        },
        "sequenceNumber" => "10000000342325606001",
        "network" => "ETH_MAINNET"
      }
    }
  end
end
