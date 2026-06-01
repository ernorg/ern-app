# frozen_string_literal: true

require "test_helper"

class ContractEventProcessorTest < ActiveSupport::TestCase
  fixtures :contracts

  def setup
    @processor = ContractEventProcessor.new
  end

  test "decodes harvest args using v2 field names when contract_version is 2" do
    # totalYield, rewardAmount, protocolFee, streamDuration
    values = [1000, 200, 20, 3600].map { |value| value.to_s(16).rjust(64, "0") }.join
    log = { "topics" => [], "data" => "0x#{values}" }

    args = @processor.send(:decode_event_args, "Harvest", log, contract_version: 2)

    assert_equal "1000", args["totalYield"]
    assert_equal "200", args["rewardAmount"]
    assert_equal "20", args["protocolFee"]
    assert_equal "3600", args["streamDuration"]
    assert_nil args["cumulativeRewardPerShare"]
  end

  test "stores rewards claimed as distinct claims per contract event even with same transaction hash" do
    contract = contracts(:usdc_contract)
    shared_tx_hash = "0x#{SecureRandom.hex(32)}"

    first_event = ContractEvent.create!(
      event_name: ContractEvent::REWARDS_CLAIMED,
      transaction_hash: shared_tx_hash,
      log_index: 0,
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 1000,
      contract_address: contract.address,
      block_timestamp: Time.current,
      args: { "user" => "0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "amount" => "100" }
    )
    second_event = ContractEvent.create!(
      event_name: ContractEvent::REWARDS_CLAIMED,
      transaction_hash: shared_tx_hash,
      log_index: 1,
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 1000,
      contract_address: contract.address,
      block_timestamp: Time.current,
      args: { "user" => "0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb", "amount" => "250" }
    )

    assert_difference -> { Claim.count }, 2 do
      @processor.process_pending_events
    end

    first_claim = Claim.find_by!(contract_event_id: first_event.id)
    second_claim = Claim.find_by!(contract_event_id: second_event.id)

    assert_equal shared_tx_hash, first_claim.transaction_hash
    assert_equal shared_tx_hash, second_claim.transaction_hash
    assert_not_equal first_claim.id, second_claim.id
  end
end
