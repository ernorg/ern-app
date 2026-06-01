# frozen_string_literal: true

# == Schema Information
#
# Table name: wallets
# Database name: primary
#
#  id                    :bigint           not null, primary key
#  address               :string           not null
#  admin                 :boolean          default(FALSE), not null
#  first_connected_at    :datetime
#  last_connect_at       :datetime
#  last_ip               :string
#  locked_to_referral_at :datetime
#  message               :string
#  message_generated_at  :datetime
#  referral_code         :string           not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  locked_to_referral_id :bigint
#
# Indexes
#
#  index_wallets_on_address                (address) UNIQUE
#  index_wallets_on_locked_to_referral_id  (locked_to_referral_id)
#  index_wallets_on_referral_code          (referral_code) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (locked_to_referral_id => referrals.id)
#
class WalletSerializer < Blueprinter::Base
  fields :address, :referral_code
end
