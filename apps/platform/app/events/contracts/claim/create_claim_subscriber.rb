# frozen_string_literal: true

module Contracts
  module Claim
    class CreateClaimSubscriber < BaseSubscriber
      subscribe_to "contract.rewards_claimed" do |event|
        contract_event = event[:contract_event]
        contract = Contract.find_by_address(contract_event.contract_address)
        next unless contract

        ::Claim.find_or_create_by!(contract_event_id: contract_event.id) do |c|
          c.contract = contract
          c.wallet_address = contract_event.args["user"]
          c.amount = contract_event.args["amount"]
          c.block_number = contract_event.block_number
          c.block_timestamp = contract_event.block_timestamp
          c.contract_event = contract_event
          c.transaction_hash = contract_event.transaction_hash
        end

        Rails.logger.info "[CreateClaimSubscriber] RewardsClaimed: user=#{contract_event.args['user']} amount=#{contract_event.args['amount']}"
      end
    end
  end
end
