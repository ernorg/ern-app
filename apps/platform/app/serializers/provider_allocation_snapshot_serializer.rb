# frozen_string_literal: true

# == Schema Information
#
# Table name: provider_allocation_snapshots
# Database name: primary
#
#  id             :bigint           not null, primary key
#  allocations    :jsonb            not null
#  effective_from :datetime         not null
#  source         :string           default("manual"), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  contract_id    :bigint           not null
#
# Indexes
#
#  idx_provider_alloc_contract_effective  (contract_id,effective_from) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (contract_id => contracts.id)
#
class ProviderAllocationSnapshotSerializer < Blueprinter::Base
  field :allocations
  field :source
  field :effective_from do |snap|
    snap.effective_from.iso8601
  end
end
