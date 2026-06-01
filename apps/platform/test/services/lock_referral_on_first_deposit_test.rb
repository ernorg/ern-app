# frozen_string_literal: true

require "test_helper"

class LockReferralOnFirstDepositTest < ActiveSupport::TestCase
  def setup
    @user_address = "0x#{SecureRandom.hex(20)}"
    @referrer_address = "0x#{SecureRandom.hex(20)}"
    @wallet = Wallet.create!(address: @user_address)
    @referrer_wallet = Wallet.create!(address: @referrer_address)
    @referral = Referral.create!(
      wallet: @wallet,
      referred_by_wallet: @referrer_wallet,
      referral_code: "TEST-CODE"
    )
    @contract_event = create_deposit_event(@user_address)
    # Referrer must have a deposit for the referral to lock
    create_referrer_deposit
  end

  test "locks referral on first deposit" do
    assert_nil @wallet.locked_to_referral_id
    assert_nil @wallet.locked_to_referral_at

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.success?
    assert_equal @wallet, result.wallet
    assert_equal @referral, result.referral

    @wallet.reload
    @referral.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
    assert_not_nil @wallet.locked_to_referral_at
    assert @referral.locked
    assert_not_nil @referral.expired_at
    # Default expiry is 12 months
    expected_expired_at = @wallet.locked_to_referral_at + 12.months
    assert_in_delta expected_expired_at, @referral.expired_at, 1.second
  end

  test "sets expired_at based on config expiry months" do
    Config.find_or_create_by!(name: "referral_expiry_months") do |config|
      config.value = "6"
    end.update!(value: "6")

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.success?

    @wallet.reload
    @referral.reload
    expected_expired_at = @wallet.locked_to_referral_at + 6.months
    assert_in_delta expected_expired_at, @referral.expired_at, 1.second
  end

  test "fails if wallet does not exist" do
    non_existent_address = "0x#{SecureRandom.hex(20)}"
    result = LockReferralOnFirstDeposit.call(non_existent_address, @contract_event)

    assert result.failed?
    assert_equal "Wallet not found", result.error
  end

  test "fails if wallet already has previous deposits" do
    # Create a previous processed deposit event (single insert so it is always visible to the query)
    previous_event = ContractEvent.create!(
      event_name: ContractEvent::DEPOSIT,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 1,
      log_index: 2,
      contract_address: "0x#{SecureRandom.hex(20)}",
      owner_address: Wallet.normalize_address(@user_address),
      args: { user: @user_address, amount: 1000 },
      processed_at: 1.hour.ago
    )
    refute_equal @contract_event.id, previous_event.id

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.failed?
    assert_equal "Already has previous deposits", result.error

    @wallet.reload
    assert_nil @wallet.locked_to_referral_id
  end

  test "fails if wallet already has locked referral" do
    original_locked_at = 1.hour.ago
    @wallet.update!(
      locked_to_referral_id: @referral.id,
      locked_to_referral_at: original_locked_at
    )

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.failed?
    assert_equal "Already locked to a referral", result.error

    @wallet.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
    # Ensure timestamp wasn't updated (should remain approximately 1 hour ago)
    assert_operator @wallet.locked_to_referral_at, :<, 30.minutes.ago
  end

  test "fails if wallet has no referrals" do
    wallet_without_referral = Wallet.create!(address: "0x#{SecureRandom.hex(20)}")
    event = create_deposit_event(wallet_without_referral.address)

    result = LockReferralOnFirstDeposit.call(wallet_without_referral.address, event)

    assert result.failed?
    assert_equal "No signup referral found", result.error

    wallet_without_referral.reload
    assert_nil wallet_without_referral.locked_to_referral_id
  end

  test "fails if referral has no referrer wallet" do
    referral_without_referrer = Referral.create!(
      wallet: Wallet.create!(address: "0x#{SecureRandom.hex(20)}"),
      referral_code: "NO-REFERRER"
    )
    event = create_deposit_event(referral_without_referrer.wallet.address)

    result = LockReferralOnFirstDeposit.call(referral_without_referrer.wallet.address, event)

    assert result.failed?
    assert_equal "No referrer wallet", result.error

    referral_without_referrer.wallet.reload
    assert_nil referral_without_referrer.wallet.locked_to_referral_id
  end

  test "fails if referrer has no deposits when require_referrer_deposit is enabled" do
    Config.find_or_create_by!(name: "require_referrer_deposit") do |config|
      config.value = "true"
    end.update!(value: "true")

    referrer_without_deposits = Wallet.create!(address: "0x#{SecureRandom.hex(20)}")
    wallet_with_referrer = Wallet.create!(address: "0x#{SecureRandom.hex(20)}")
    Referral.create!(
      wallet: wallet_with_referrer,
      referred_by_wallet: referrer_without_deposits,
      referral_code: "NO-REFERRER-DEPOSITS"
    )
    event = create_deposit_event(wallet_with_referrer.address)

    result = LockReferralOnFirstDeposit.call(wallet_with_referrer.address, event)

    assert result.failed?
    assert_equal "Referrer has no deposits", result.error

    wallet_with_referrer.reload
    assert_nil wallet_with_referrer.locked_to_referral_id
  end

  test "succeeds if referrer has no deposits when require_referrer_deposit is disabled" do
    Config.find_or_create_by!(name: "require_referrer_deposit") do |config|
      config.value = "false"
    end.update!(value: "false")

    referrer_without_deposits = Wallet.create!(address: "0x#{SecureRandom.hex(20)}")
    wallet_with_referrer = Wallet.create!(address: "0x#{SecureRandom.hex(20)}")
    referral = Referral.create!(
      wallet: wallet_with_referrer,
      referred_by_wallet: referrer_without_deposits,
      referral_code: "NO-REFERRER-DEPOSITS"
    )
    event = create_deposit_event(wallet_with_referrer.address)

    result = LockReferralOnFirstDeposit.call(wallet_with_referrer.address, event)

    assert result.success?

    wallet_with_referrer.reload
    assert_equal referral.id, wallet_with_referrer.locked_to_referral_id
  end

  test "fails if referral cookie has expired" do
    Config.find_or_create_by!(name: "referral_cookie_max_age_in_days") do |config|
      config.value = "30"
    end.update!(value: "30")

    # Create referral that is older than the max age
    @referral.update!(created_at: 31.days.ago)

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.failed?
    assert_equal "Referral cookie expired", result.error

    @wallet.reload
    assert_nil @wallet.locked_to_referral_id
  end

  test "succeeds if referral cookie has not expired" do
    Config.find_or_create_by!(name: "referral_cookie_max_age_in_days") do |config|
      config.value = "30"
    end.update!(value: "30")

    # Create referral that is within the max age
    @referral.update!(created_at: 29.days.ago)

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.success?

    @wallet.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
  end

  test "excludes current event when checking for previous deposits" do
    # Mark current event as processed but don't count it
    @contract_event.update!(processed_at: Time.current)

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.success?

    @wallet.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
  end

  test "handles address without 0x prefix" do
    address_without_prefix = @user_address[2..] # Remove 0x
    event = create_deposit_event(address_without_prefix)

    result = LockReferralOnFirstDeposit.call(address_without_prefix, event)

    assert result.success?

    @wallet.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
  end

  test "handles lowercase address" do
    lowercase_address = @user_address.downcase
    event = create_deposit_event(lowercase_address)

    result = LockReferralOnFirstDeposit.call(lowercase_address, event)

    assert result.success?

    @wallet.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
  end

  test "handles uppercase address" do
    uppercase_address = @user_address.upcase
    event = create_deposit_event(uppercase_address)

    result = LockReferralOnFirstDeposit.call(uppercase_address, event)

    assert result.success?

    @wallet.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
  end

  test "only counts processed deposit events" do
    # Create an unprocessed deposit event (should not count)
    unprocessed_event = create_deposit_event(@user_address)
    unprocessed_event.update!(processed_at: nil)

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.success?

    @wallet.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
  end

  test "only counts deposit events, not other event types" do
    # Create a processed withdraw event (should not count)
    withdraw_event = ContractEvent.create!(
      event_name: ContractEvent::WITHDRAW,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 1,
      log_index: 1,
      contract_address: "0x#{SecureRandom.hex(20)}",
      args: { user: @user_address, amount: 1000 },
      processed_at: 1.hour.ago
    )

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.success?

    @wallet.reload
    assert_equal @referral.id, @wallet.locked_to_referral_id
  end

  test "handles case-insensitive address matching in previous deposits check" do
    # Create a previous deposit with different case
    previous_address = @user_address.upcase
    previous_event = create_deposit_event(previous_address)
    previous_event.update!(processed_at: 1.hour.ago)

    result = LockReferralOnFirstDeposit.call(@user_address, @contract_event)

    assert result.failed?

    @wallet.reload
    assert_nil @wallet.locked_to_referral_id
  end

  private

  def create_deposit_event(user_address)
    ContractEvent.create!(
      event_name: ContractEvent::DEPOSIT,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 1,
      log_index: 1,
      contract_address: "0x#{SecureRandom.hex(20)}",
      owner_address: Wallet.normalize_address(user_address),
      args: { user: user_address, amount: 1000 }
    )
  end

  def create_referrer_deposit
    event = create_deposit_event(@referrer_address)
    event.update!(processed_at: 1.hour.ago)
    event
  end
end
