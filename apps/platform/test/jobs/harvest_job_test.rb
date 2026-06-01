# frozen_string_literal: true

require "test_helper"
require "ostruct"

class HarvestJobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  fixtures :contracts, :configs

  def setup
    @contract = contracts(:usdt_contract)

    # Store original env values
    @original_harvester_key = ENV["HARVESTER_PRIVATE_KEY"]
    @original_rpc_url = ENV["ETH_RPC_URL"]

    # Set up eth_rpc_url config for tests
    Config.find_or_create_by!(name: "eth_rpc_url") do |config|
      config.value = "http://localhost:8545"
    end
  end

  def teardown
    # Restore original env values
    if @original_harvester_key
      ENV["HARVESTER_PRIVATE_KEY"] = @original_harvester_key
    else
      ENV.delete("HARVESTER_PRIVATE_KEY")
    end

    if @original_rpc_url
      ENV["ETH_RPC_URL"] = @original_rpc_url
    else
      ENV.delete("ETH_RPC_URL")
    end
  end

  # === Configuration Tests ===

  test "discards job when no private key is configured" do
    # Stub address to return nil (simulates no private key)
    # The job has `discard_on ArgumentError` so it won't raise, but will be discarded
    EthTransactionClient.stub_any_instance(:address, nil) do
      # Should complete without raising (job is discarded)
      assert_nothing_raised do
        HarvestJob.perform_now(@contract)
      end
    end

    # Contract's last_harvest_at should not be updated since job was discarded
    @contract.reload
    assert @contract.last_harvest_at < 1.minute.ago
  end

  # === canHarvest() Response Tests ===

  test "skips harvest when canHarvest returns false" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    EthTransactionClient.stub_any_instance(:can_harvest?, [ false, 0 ]) do
      # Should complete without error, but not submit a transaction
      HarvestJob.perform_now(@contract)
    end

    # Contract's last_harvest_at should not be updated
    @contract.reload
    assert @contract.last_harvest_at < 1.minute.ago
  end

  test "skips harvest when yield amount is zero" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    EthTransactionClient.stub_any_instance(:can_harvest?, [ true, 0 ]) do
      HarvestJob.perform_now(@contract)
    end

    # Contract's last_harvest_at should not be updated
    @contract.reload
    assert @contract.last_harvest_at < 1.minute.ago
  end

  # === Successful Harvest Tests ===

  test "submits harvest and waits for confirmation" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    tx_hash = "0x#{SecureRandom.hex(32)}"
    block_number = 12345
    receipt = build_harvest_receipt(tx_hash, block_number)

    stub_fresh_exchange_rates do
      EthTransactionClient.stub_any_instance(:can_harvest?, [ true, 1000000 ]) do
        EthTransactionClient.stub_any_instance(:harvest, tx_hash) do
          EthTransactionClient.stub_any_instance(:wait_for_confirmation, receipt) do
            EthRpcClient.stub_any_instance(:call, rpc_stub_response) do
              HarvestJob.perform_now(@contract)
            end
          end
        end
      end
    end

    # Contract's last_harvest_at should be updated
    @contract.reload
    assert @contract.last_harvest_at > 1.minute.ago
  end

  test "updates contract last_harvest_at after successful harvest" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    tx_hash = "0x#{SecureRandom.hex(32)}"
    block_number = 12345
    receipt = build_harvest_receipt(tx_hash, block_number)

    old_harvest_at = @contract.last_harvest_at

    stub_fresh_exchange_rates do
      EthTransactionClient.stub_any_instance(:can_harvest?, [ true, 1000000 ]) do
        EthTransactionClient.stub_any_instance(:harvest, tx_hash) do
          EthTransactionClient.stub_any_instance(:wait_for_confirmation, receipt) do
            EthRpcClient.stub_any_instance(:call, rpc_stub_response) do
              HarvestJob.perform_now(@contract)
            end
          end
        end
      end
    end

    @contract.reload
    assert @contract.last_harvest_at > old_harvest_at
    assert @contract.last_harvest_at > 1.minute.ago
  end

  # === Error Handling Configuration Tests ===
  # Note: Testing actual retry behavior requires integration tests.
  # These tests verify the job class has the expected configuration.

  test "job class exists and is an ApplicationJob" do
    assert defined?(HarvestJob), "HarvestJob should be defined"
    assert HarvestJob < ApplicationJob, "HarvestJob should inherit from ApplicationJob"
  end

  test "job uses default queue" do
    assert_equal "default", HarvestJob.queue_name
  end

  # === Edge Cases ===

  test "handles receipt with no Harvest event log" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    tx_hash = "0x#{SecureRandom.hex(32)}"
    block_number = 12345

    # Receipt with no logs (e.g., harvest found no yield)
    receipt = {
      "status" => "0x1",
      "blockNumber" => "0x#{block_number.to_s(16)}",
      "logs" => []
    }

    initial_event_count = ContractEvent.count

    stub_fresh_exchange_rates do
      EthTransactionClient.stub_any_instance(:can_harvest?, [ true, 1000000 ]) do
        EthTransactionClient.stub_any_instance(:harvest, tx_hash) do
          EthTransactionClient.stub_any_instance(:wait_for_confirmation, receipt) do
            HarvestJob.perform_now(@contract)
          end
        end
      end
    end

    # Should not create a ContractEvent when no Harvest log
    assert_equal initial_event_count, ContractEvent.count

    # But should still update last_harvest_at
    @contract.reload
    assert @contract.last_harvest_at > 1.minute.ago
  end

  test "handles receipt with other events but no Harvest event" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    tx_hash = "0x#{SecureRandom.hex(32)}"
    block_number = 12345

    # Receipt with some other event
    receipt = {
      "status" => "0x1",
      "blockNumber" => "0x#{block_number.to_s(16)}",
      "logs" => [
        {
          "topics" => [ "0xdifferent_event_topic" ],
          "address" => @contract.address,
          "data" => "0x",
          "blockHash" => "0x#{SecureRandom.hex(32)}",
          "blockNumber" => "0x#{block_number.to_s(16)}",
          "logIndex" => "0x0"
        }
      ]
    }

    stub_fresh_exchange_rates do
      EthTransactionClient.stub_any_instance(:can_harvest?, [ true, 1000000 ]) do
        EthTransactionClient.stub_any_instance(:harvest, tx_hash) do
          EthTransactionClient.stub_any_instance(:wait_for_confirmation, receipt) do
            HarvestJob.perform_now(@contract)
          end
        end
      end
    end

    # Should still complete and update last_harvest_at
    @contract.reload
    assert @contract.last_harvest_at > 1.minute.ago
  end

  # === Price Fail-Safe Tests ===

  test "retries when exchange rates are older than PRICE_STALENESS_THRESHOLD" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    stale_time = Time.current - HarvestJob::PRICE_STALENESS_THRESHOLD - 1.minute
    asset = @contract.underlying_asset
    stale_rates = {
      "WBTC" => { price: 100_000.0, last_updated_at: stale_time },
      asset => { price: 1.0, last_updated_at: stale_time }
    }

    AlchemyPricesClient.stub_any_instance(:exchange_rates_with_timestamps, stale_rates) do
      EthTransactionClient.stub_any_instance(:can_harvest?, [ true, 1_000_000 ]) do
        assert_enqueued_with(job: HarvestJob) do
          HarvestJob.perform_now(@contract)
        end
      end
    end

    @contract.reload
    assert @contract.last_harvest_at < 1.minute.ago
  end

  test "retries when exchange rates return nil prices" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    asset = @contract.underlying_asset
    nil_rates = {
      "WBTC" => { price: nil, last_updated_at: Time.current },
      asset => { price: nil, last_updated_at: Time.current }
    }

    AlchemyPricesClient.stub_any_instance(:exchange_rates_with_timestamps, nil_rates) do
      EthTransactionClient.stub_any_instance(:can_harvest?, [ true, 1_000_000 ]) do
        assert_enqueued_with(job: HarvestJob) do
          HarvestJob.perform_now(@contract)
        end
      end
    end

    @contract.reload
    assert @contract.last_harvest_at < 1.minute.ago
  end

  test "retries when calculated min_out is zero due to tiny yield" do
    ENV["HARVESTER_PRIVATE_KEY"] = valid_private_key

    asset = @contract.underlying_asset
    fresh_rates = {
      "WBTC" => { price: 100_000.0, last_updated_at: Time.current },
      asset => { price: 1.0, last_updated_at: Time.current }
    }

    # yield of 1 (smallest unit) → wBTC value rounds to 0
    AlchemyPricesClient.stub_any_instance(:exchange_rates_with_timestamps, fresh_rates) do
      EthTransactionClient.stub_any_instance(:can_harvest?, [ true, 1 ]) do
        assert_enqueued_with(job: HarvestJob) do
          HarvestJob.perform_now(@contract)
        end
      end
    end

    @contract.reload
    assert @contract.last_harvest_at < 1.minute.ago
  end

  private

  def stub_fresh_exchange_rates(&block)
    asset = @contract.underlying_asset
    fresh_rates = {
      "WBTC" => { price: 100_000.0, last_updated_at: Time.current },
      asset => { price: 1.0, last_updated_at: Time.current }
    }
    AlchemyPricesClient.stub_any_instance(:exchange_rates_with_timestamps, fresh_rates, &block)
  end

  # A valid test private key (Anvil account 9)
  def valid_private_key
    "2a871d0798f97d79848a013d4936a73bf4cc922c825d33c1cf7073dff6d409c6"
  end

  def build_harvest_receipt(tx_hash, block_number)
    # Harvest event topic
    harvest_topic = "0x243f485011fbdc7e8b98333fcacc9182c3142988b75c6a46fafdf874caa88f6a"

    # Encode harvest event data: underlyingYield, rewardBought, feeTaken, cumulativeRewardPerShare
    # Each is 32 bytes (64 hex chars)
    underlying_yield = "1000000".to_i.to_s(16).rjust(64, "0")
    reward_bought = "500000".to_i.to_s(16).rjust(64, "0")
    fee_taken = "50000".to_i.to_s(16).rjust(64, "0")
    cumulative_reward = "100000000".to_i.to_s(16).rjust(64, "0")
    data = "0x#{underlying_yield}#{reward_bought}#{fee_taken}#{cumulative_reward}"

    {
      "status" => "0x1",
      "blockNumber" => "0x#{block_number.to_s(16)}",
      "blockHash" => "0x#{SecureRandom.hex(32)}",
      "transactionHash" => tx_hash,
      "logs" => [
        {
          "topics" => [ harvest_topic ],
          "address" => @contract.address,
          "data" => data,
          "blockHash" => "0x#{SecureRandom.hex(32)}",
          "blockNumber" => "0x#{block_number.to_s(16)}",
          "logIndex" => "0x0"
        }
      ]
    }
  end

  # Stub response for EthRpcClient.call - returns a valid totalSupply/balanceOf response
  def rpc_stub_response
    # Return a hex-encoded value (1000 tokens with 18 decimals)
    { "result" => "0x" + ("0" * 64) }
  end
end
