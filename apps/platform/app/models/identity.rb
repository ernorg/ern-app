# frozen_string_literal: true

# == Schema Information
#
# Table name: identities
# Database name: primary
#
#  id               :bigint           not null, primary key
#  access_token     :text
#  avatar_url       :string
#  email            :string
#  name             :string
#  provider         :string           not null
#  refresh_token    :text
#  token_expires_at :datetime
#  uid              :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  user_id          :bigint           not null
#
# Indexes
#
#  index_identities_on_provider_and_uid      (provider,uid) UNIQUE
#  index_identities_on_user_id               (user_id)
#  index_identities_on_user_id_and_provider  (user_id,provider) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class Identity < ApplicationRecord
  belongs_to :user

  encrypts :access_token
  encrypts :refresh_token

  validates :provider, presence: true
  validates :uid, presence: true, uniqueness: { scope: :provider }
  validates :provider, uniqueness: { scope: :user_id }
end
