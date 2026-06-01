# frozen_string_literal: true

# == Schema Information
#
# Table name: vault_interests
# Database name: primary
#
#  id          :bigint           not null, primary key
#  email       :string           not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  contract_id :bigint           not null
#
# Indexes
#
#  index_vault_interests_on_contract_id            (contract_id)
#  index_vault_interests_on_email_and_contract_id  (email,contract_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (contract_id => contracts.id)
#
class VaultInterest < ApplicationRecord
  belongs_to :contract

  validates :email, presence: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP },
                    uniqueness: { scope: :contract_id, case_sensitive: false }

  before_validation :normalize_email

  private

  def normalize_email
    self.email = email&.strip&.downcase
  end
end
