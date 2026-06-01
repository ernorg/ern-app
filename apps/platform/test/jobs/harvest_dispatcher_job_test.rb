# frozen_string_literal: true

require "test_helper"

class HarvestDispatcherJobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  fixtures :contracts, :configs

  # === Dispatching Tests ===

  test "dispatches HarvestJob for contracts with nil last_harvest_at" do
    # new_contract has last_harvest_at: nil
    contract = contracts(:new_contract)
    assert_nil contract.last_harvest_at

    assert_enqueued_with(job: HarvestJob, args: [ contract ]) do
      HarvestDispatcherJob.perform_now
    end
  end

  test "dispatches HarvestJob when last_harvest_at exceeds interval" do
    # usdt_contract has last_harvest_at: 12.hours.ago (exceeds default 6-hour interval)
    contract = contracts(:usdt_contract)
    assert contract.last_harvest_at < 6.hours.ago

    assert_enqueued_with(job: HarvestJob, args: [ contract ]) do
      HarvestDispatcherJob.perform_now
    end
  end

  test "skips contracts with recent last_harvest_at within interval" do
    # usdc_contract has last_harvest_at: 1.hour.ago (within 6-hour interval)
    contract = contracts(:usdc_contract)
    assert contract.last_harvest_at > 6.hours.ago

    # Should NOT enqueue for usdc_contract
    # Clear existing jobs first
    clear_enqueued_jobs

    HarvestDispatcherJob.perform_now

    # usdc_contract should not be in the enqueued jobs
    enqueued_contract_ids = enqueued_contract_ids_for(HarvestJob)
    refute_includes enqueued_contract_ids, contract.id
  end

  test "skips inactive contracts" do
    # inactive_contract has active: false
    contract = contracts(:inactive_contract)
    refute contract.active

    clear_enqueued_jobs

    HarvestDispatcherJob.perform_now

    # inactive_contract should not be in the enqueued jobs
    enqueued_contract_ids = enqueued_contract_ids_for(HarvestJob)
    refute_includes enqueued_contract_ids, contract.id
  end

  # === Configuration Tests ===

  test "uses custom harvest_interval_hours from Config" do
    # Set a longer interval so usdt_contract (12 hours old) is now within interval
    Config.find_or_create_by!(name: "harvest_interval_hours") do |config|
      config.value = "24"
    end.update!(value: "24")

    # usdt_contract has last_harvest_at: 12.hours.ago
    # With 24-hour interval, it should be skipped
    contract = contracts(:usdt_contract)

    clear_enqueued_jobs

    HarvestDispatcherJob.perform_now

    # usdt_contract should NOT be enqueued with 24-hour interval
    enqueued_contract_ids = enqueued_contract_ids_for(HarvestJob)
    refute_includes enqueued_contract_ids, contract.id
  end

  test "uses short interval to include recent harvests" do
    # Set a very short interval so usdc_contract (1 hour old) becomes eligible
    Config.find_or_create_by!(name: "harvest_interval_hours") do |config|
      config.value = "0"
    end.update!(value: "0")

    # usdc_contract has last_harvest_at: 1.hour.ago
    # With 0-hour interval, everything should be dispatched
    contract = contracts(:usdc_contract)

    assert_enqueued_with(job: HarvestJob, args: [ contract ]) do
      HarvestDispatcherJob.perform_now
    end
  end

  test "defaults to 6 hours when harvest_interval_hours config is missing" do
    # Ensure no config exists
    Config.where(name: "harvest_interval_hours").destroy_all

    # usdc_contract (1 hour old) should be skipped with default 6-hour interval
    # usdt_contract (12 hours old) should be dispatched
    # new_contract (nil) should be dispatched

    clear_enqueued_jobs

    HarvestDispatcherJob.perform_now

    enqueued_contract_ids = enqueued_contract_ids_for(HarvestJob)

    # usdc_contract should be skipped (within 6 hours)
    refute_includes enqueued_contract_ids, contracts(:usdc_contract).id

    # usdt_contract should be dispatched (older than 6 hours)
    assert_includes enqueued_contract_ids, contracts(:usdt_contract).id

    # new_contract should be dispatched (nil last_harvest_at)
    assert_includes enqueued_contract_ids, contracts(:new_contract).id
  end

  # === Multiple Contracts Tests ===

  test "dispatches for multiple eligible contracts" do
    # Ensure no config (use default 6-hour interval)
    Config.where(name: "harvest_interval_hours").destroy_all

    clear_enqueued_jobs

    HarvestDispatcherJob.perform_now

    enqueued_contract_ids = enqueued_contract_ids_for(HarvestJob)

    # Should have dispatched for usdt_contract and new_contract
    assert_includes enqueued_contract_ids, contracts(:usdt_contract).id
    assert_includes enqueued_contract_ids, contracts(:new_contract).id

    # Should NOT have dispatched for usdc_contract (too recent) or inactive_contract
    refute_includes enqueued_contract_ids, contracts(:usdc_contract).id
    refute_includes enqueued_contract_ids, contracts(:inactive_contract).id
  end

  test "dispatches zero jobs when no contracts are eligible" do
    # Set a very long interval so no contracts are eligible
    Config.find_or_create_by!(name: "harvest_interval_hours") do |config|
      config.value = "1000"
    end.update!(value: "1000")

    # Also set last_harvest_at on new_contract so it's not nil
    contracts(:new_contract).update!(last_harvest_at: 1.hour.ago)

    clear_enqueued_jobs

    HarvestDispatcherJob.perform_now

    # Only active contracts should be considered, and none should be eligible
    enqueued_contract_ids = enqueued_contract_ids_for(HarvestJob)
    assert_empty enqueued_contract_ids
  end

  private

  def enqueued_jobs_with(job:)
    enqueued_jobs.select { |j| j[:job] == job }
  end

  # Extract contract IDs from enqueued jobs (handles GlobalID format)
  def enqueued_contract_ids_for(job_class)
    enqueued_jobs_with(job: job_class).map do |job|
      arg = job[:args].first
      if arg.is_a?(Hash) && arg["_aj_globalid"]
        # Extract ID from GlobalID string like "gid://app/Contract/123"
        arg["_aj_globalid"].split("/").last.to_i
      elsif arg.respond_to?(:id)
        arg.id
      else
        arg
      end
    end
  end
end
