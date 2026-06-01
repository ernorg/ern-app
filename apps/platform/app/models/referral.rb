# == Schema Information
#
# Table name: referrals
# Database name: primary
#
#  id                    :bigint           not null, primary key
#  expired_at            :datetime
#  locked                :boolean          default(FALSE), not null
#  referral_code         :string           not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  referred_by_wallet_id :integer
#  wallet_id             :integer          not null
#
# Indexes
#
#  index_referrals_on_referral_code          (referral_code)
#  index_referrals_on_referred_by_wallet_id  (referred_by_wallet_id)
#  index_referrals_on_wallet_id              (wallet_id) UNIQUE
#  index_referrals_on_wallet_id_locked       (wallet_id) UNIQUE WHERE (locked = true)
#
# Foreign Keys
#
#  fk_rails_...  (referred_by_wallet_id => wallets.id)
#  fk_rails_...  (wallet_id => wallets.id)
#

# frozen_string_literal: true

class Referral < ApplicationRecord
  belongs_to :wallet
  belongs_to :referred_by_wallet, class_name: "Wallet", optional: true
  has_one :locked_wallets, class_name: "Wallet", foreign_key: :locked_to_referral_id,
                            dependent: :nullify, inverse_of: :locked_to_referral

  validates :referral_code, presence: true
  validates :wallet_id, uniqueness: true
  validates :wallet_id, uniqueness: { scope: :locked }
  validate :cannot_refer_itself

  scope :locked, -> { where(locked: true) }

  def self.cookie_max_age
    Config.get_int("referral_cookie_max_age_in_days", default: 30).days
  end

  private

  def cannot_refer_itself
    return unless referred_by_wallet_id.present?

    if wallet_id == referred_by_wallet_id
      errors.add(:referred_by_wallet_id, "cannot refer itself")
    end
  end
end
