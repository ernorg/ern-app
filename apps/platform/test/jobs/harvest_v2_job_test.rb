# frozen_string_literal: true

require "test_helper"

class HarvestV2JobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  fixtures :contracts, :configs

  PROVIDER_A = "0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  PROVIDER_B = "0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
  ROUTER     = "0xcccccccccccccccccccccccccccccccccccccccc"

  def setup
    @contract = contracts(:usdt_v2_contract)
    @original_harvester_key = ENV["HARVESTER_V2_PRIVATE_KEY"]
    ENV["HARVESTER_V2_PRIVATE_KEY"] = valid_private_key

    Config.find_or_create_by!(name: "eth_rpc_url") { |c| c.value = "http://localhost:8545" }
  end

  def teardown
    if @original_harvester_key
      ENV["HARVESTER_V2_PRIVATE_KEY"] = @original_harvester_key
    else
      ENV.delete("HARVESTER_V2_PRIVATE_KEY")
    end
  end

  # === Configuration ===

  test "discards when no private key is configured" do
    EthTransactionClient.stub_any_instance(:address, nil) do
      assert_nothing_raised { HarvestV2Job.perform_now(@contract) }
    end

    @contract.reload
    assert @contract.last_harvest_at.nil? || @contract.last_harvest_at < 1.minute.ago
  end

  test "inherits from ApplicationJob" do
    assert HarvestV2Job < ApplicationJob
  end

  # === No-op paths ===

  test "skips when no providers are returned" do
    mock = build_tx_mock(providers: [])

    EthTransactionClient.stub(:new, mock) do
      HarvestV2Job.perform_now(@contract)
    end

    assert_no_harvest_update
  end

  test "skips when no provider has positive yield" do
    mock = build_tx_mock(
      providers: [PROVIDER_A],
      yield_per_provider: { PROVIDER_A => 0 }
    )

    EthTransactionClient.stub(:new, mock) do
      HarvestV2Job.perform_now(@contract)
    end

    assert_no_harvest_update
  end

  test "skips paused providers" do
    mock = build_tx_mock(
      providers: [PROVIDER_A, PROVIDER_B],
      status_per_provider: { PROVIDER_A => 1, PROVIDER_B => 0 },
      yield_per_provider: { PROVIDER_A => 500_000, PROVIDER_B => 0 }
    )

    EthTransactionClient.stub(:new, mock) do
      HarvestV2Job.perform_now(@contract)
    end

    assert_no_harvest_update
  end

  # === Successful harvest ===

  test "submits harvest and updates last_harvest_at" do
    tx_hash = "0x#{SecureRandom.hex(32)}"
    receipt = { "status" => "0x1", "blockNumber" => "0x3039" }

    mock = build_tx_mock(
      providers: [PROVIDER_A, PROVIDER_B],
      yield_per_provider: { PROVIDER_A => 500_000, PROVIDER_B => 100_000 },
      routers: [ROUTER],
      harvest_v2_result: tx_hash,
      confirmation_result: receipt
    )

    EthTransactionClient.stub(:new, mock) do
      Rails.stub(:env, ActiveSupport::EnvironmentInquirer.new("development")) do
        HarvestV2Job.perform_now(@contract)
      end
    end

    @contract.reload
    assert @contract.last_harvest_at > 1.minute.ago
  end

  test "passes only providers with positive yield to harvest" do
    tx_hash = "0x#{SecureRandom.hex(32)}"
    receipt = { "status" => "0x1", "blockNumber" => "0x3039" }
    harvested_providers = nil

    mock = build_tx_mock(
      providers: [PROVIDER_A, PROVIDER_B],
      yield_per_provider: { PROVIDER_A => 500_000, PROVIDER_B => 0 },
      routers: [ROUTER],
      harvest_v2_result: tx_hash,
      confirmation_result: receipt,
      on_harvest: ->(_, providers:, **) { harvested_providers = providers }
    )

    EthTransactionClient.stub(:new, mock) do
      Rails.stub(:env, ActiveSupport::EnvironmentInquirer.new("development")) do
        HarvestV2Job.perform_now(@contract)
      end
    end

    assert_equal [PROVIDER_A], harvested_providers
  end

  # === Min rate calculation ===

  test "uses min_rate=1 in development" do
    tx_hash = "0x#{SecureRandom.hex(32)}"
    receipt = { "status" => "0x1", "blockNumber" => "0x3039" }
    captured_min_rate = nil

    mock = build_tx_mock(
      providers: [PROVIDER_A],
      yield_per_provider: { PROVIDER_A => 1_000_000 },
      routers: [ROUTER],
      harvest_v2_result: tx_hash,
      confirmation_result: receipt,
      on_harvest: ->(_, min_rate:, **) { captured_min_rate = min_rate }
    )

    EthTransactionClient.stub(:new, mock) do
      Rails.stub(:env, ActiveSupport::EnvironmentInquirer.new("development")) do
        HarvestV2Job.perform_now(@contract)
      end
    end

    assert_equal 1, captured_min_rate
  end

  test "calculates min_rate from oracle prices in non-development" do
    tx_hash = "0x#{SecureRandom.hex(32)}"
    receipt = { "status" => "0x1", "blockNumber" => "0x3039" }
    captured_min_rate = nil

    fresh_rates = {
      "WBTC" => { price: 100_000.0, last_updated_at: Time.current },
      "USDT" => { price: 1.0, last_updated_at: Time.current }
    }

    mock = build_tx_mock(
      providers: [PROVIDER_A],
      yield_per_provider: { PROVIDER_A => 1_000_000 },
      routers: [ROUTER],
      harvest_v2_result: tx_hash,
      confirmation_result: receipt,
      on_harvest: ->(_, min_rate:, **) { captured_min_rate = min_rate }
    )

    EthTransactionClient.stub(:new, mock) do
      AlchemyPricesClient.stub_any_instance(:exchange_rates_with_timestamps, fresh_rates) do
        Rails.stub(:env, ActiveSupport::EnvironmentInquirer.new("production")) do
          HarvestV2Job.perform_now(@contract)
        end
      end
    end

    # rate = (1/100_000) * (10^8 / 10^6) * 1e18 = 1e15, with 5% slippage -> 9.5e14
    expected = (1e15 * 9500 / 10_000).to_i
    assert_equal expected, captured_min_rate
  end

  # === Price freshness ===

  test "raises on stale prices causing retry" do
    stale_time = Time.current - HarvestV2Job::PRICE_STALENESS_THRESHOLD - 1.minute
    stale_rates = {
      "WBTC" => { price: 100_000.0, last_updated_at: stale_time },
      "USDT" => { price: 1.0, last_updated_at: stale_time }
    }

    mock = build_tx_mock(
      providers: [PROVIDER_A],
      yield_per_provider: { PROVIDER_A => 1_000_000 },
      routers: [ROUTER]
    )

    EthTransactionClient.stub(:new, mock) do
      AlchemyPricesClient.stub_any_instance(:exchange_rates_with_timestamps, stale_rates) do
        Rails.stub(:env, ActiveSupport::EnvironmentInquirer.new("production")) do
          assert_enqueued_with(job: HarvestV2Job) do
            HarvestV2Job.perform_now(@contract)
          end
        end
      end
    end

    assert_no_harvest_update
  end

  # === Error handling ===

  test "discards when no approved routers" do
    mock = build_tx_mock(
      providers: [PROVIDER_A],
      yield_per_provider: { PROVIDER_A => 500_000 },
      routers: []
    )

    EthTransactionClient.stub(:new, mock) do
      assert_nothing_raised do
        HarvestV2Job.perform_now(@contract)
      end
    end

    assert_no_harvest_update
  end

  test "retries on TransactionError" do
    mock = build_tx_mock(
      providers: [PROVIDER_A],
      yield_per_provider: { PROVIDER_A => 500_000 },
      routers: [ROUTER],
      harvest_v2_error: EthTransactionClient::TransactionError.new("reverted")
    )

    EthTransactionClient.stub(:new, mock) do
      assert_enqueued_with(job: HarvestV2Job) do
        HarvestV2Job.perform_now(@contract)
      end
    end

    assert_no_harvest_update
  end

  private

  def valid_private_key
    "2a871d0798f97d79848a013d4936a73bf4cc922c825d33c1cf7073dff6d409c6"
  end

  def assert_no_harvest_update
    @contract.reload
    assert @contract.last_harvest_at.nil? || @contract.last_harvest_at < 1.minute.ago
  end

  def build_tx_mock(
    providers: [],
    yield_per_provider: {},
    status_per_provider: {},
    routers: [ROUTER],
    harvest_v2_result: nil,
    harvest_v2_error: nil,
    confirmation_result: nil,
    on_harvest: nil
  )
    base_deposited = 1_000_000

    StubTxClient.new(
      providers:,
      yield_per_provider:,
      status_per_provider:,
      routers:,
      base_deposited:,
      harvest_v2_result:,
      harvest_v2_error:,
      confirmation_result:,
      on_harvest:
    )
  end

  class StubTxClient
    attr_reader :address

    def initialize(providers:, yield_per_provider:, status_per_provider:, routers:,
                   base_deposited:, harvest_v2_result:, harvest_v2_error:,
                   confirmation_result:, on_harvest:)
      @providers = providers
      @yield_per_provider = yield_per_provider
      @status_per_provider = status_per_provider
      @routers = routers
      @base_deposited = base_deposited
      @harvest_v2_result = harvest_v2_result
      @harvest_v2_error = harvest_v2_error
      @confirmation_result = confirmation_result
      @on_harvest = on_harvest
      @address = "0xa0ee7a142d267c1f36714e4a8f75612f20a79720"
    end

    def call_contract(addr, sig, *args)
      case sig
      when "getProviders()"
        @providers
      when "providerStatus(address)"
        @status_per_provider.fetch(args[0], 0)
      when "totalAssets()"
        @base_deposited + @yield_per_provider.fetch(addr, 0)
      when "totalDeposited()"
        @base_deposited
      when "getApprovedRouters()"
        @routers
      else
        0
      end
    end

    def harvest_v2(contract_address, providers:, min_rate:, router:, swap_data:)
      raise @harvest_v2_error if @harvest_v2_error

      @on_harvest&.call(contract_address, providers:, min_rate:, router:, swap_data:)
      @harvest_v2_result
    end

    def wait_for_confirmation(_tx_hash)
      @confirmation_result
    end
  end
end
