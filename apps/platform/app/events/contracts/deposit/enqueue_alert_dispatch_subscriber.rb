# frozen_string_literal: true

module Contracts
  module Deposit
    class EnqueueAlertDispatchSubscriber < BaseSubscriber
      subscribe_to "contract.deposit" do |event|
        contract_event = event[:contract_event]
        next unless contract_event

        AlertChannelDispatcherJob.perform_later(
          "contract.deposit",
          contract_event.id,
          Config.get("alerts_telegram_channel_id", default: "")
        )
      end
    end
  end
end
