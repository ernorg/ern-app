# frozen_string_literal: true

# Subscriber for creating wallets on deposit events
# Creates a wallet record for depositors who haven't connected their wallet via the UI
# Wallets created this way will have first_connected_at = nil
module Contracts
  module Deposit
    class CreateWalletSubscriber < BaseSubscriber
      subscribe_to "contract.deposit" do |event|
        user = event[:user]

        next if user.blank?

        # Find or create wallet - first_connected_at will be nil for deposit-created wallets
        wallet = Wallet.find_by_address(user) || Wallet.new(address: user)

        if wallet.new_record?
          wallet.save!
          Rails.logger.info "[CreateWalletSubscriber] Created wallet for depositor: #{wallet.id}"
        else
          Rails.logger.debug "[CreateWalletSubscriber] Wallet already exists: #{wallet.id}"
        end
      end
    end
  end
end
