# frozen_string_literal: true

class ContractCacheUpdateDispatcherJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "contract_cache_update_dispatcher", on_conflict: :discard

  def perform
    Contract.active.find_each do |contract|
      ContractCacheUpdateJob.perform_later(contract)
    end
  end
end
