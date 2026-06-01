# frozen_string_literal: true

# Subscriber for locking referral on first deposit
module Contracts
  module Deposit
    class LockReferralSubscriber < BaseSubscriber
      subscribe_to "contract.deposit" do |event|
        contract_event = event[:contract_event]
        user = event[:user]
        amount = event[:amount]

        Rails.logger.info "[LockReferralSubscriber] Deposit: amount=#{amount} for contract #{contract_event.contract_address}"

        # Lock referral on first deposit
        LockReferralOnFirstDeposit.call(user, contract_event)
      end
    end
  end
end
