# frozen_string_literal: true

module Contracts
  module Withdraw
    class EnqueueAlertDispatchSubscriber < BaseSubscriber
      subscribe_to "contract.withdraw" do |event|
        contract_event = event[:contract_event]
        next unless contract_event

        AlertChannelDispatcherJob.perform_later(
          "contract.withdraw",
          contract_event.id,
          Config.get("alerts_telegram_channel_id", default: "")
        )
      end
    end
  end
end
