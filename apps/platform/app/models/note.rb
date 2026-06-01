# frozen_string_literal: true

# == Schema Information
#
# Table name: notes
# Database name: primary
#
#  id               :bigint           not null, primary key
#  content          :text             not null
#  notable_type     :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  author_user_id   :bigint
#  author_wallet_id :bigint           not null
#  notable_id       :bigint           not null
#
# Indexes
#
#  index_notes_on_author_user_id                              (author_user_id)
#  index_notes_on_author_wallet_id                            (author_wallet_id)
#  index_notes_on_notable                                     (notable_type,notable_id)
#  index_notes_on_notable_type_and_notable_id_and_created_at  (notable_type,notable_id,created_at)
#
# Foreign Keys
#
#  fk_rails_...  (author_user_id => users.id)
#  fk_rails_...  (author_wallet_id => wallets.id)
#
class Note < ApplicationRecord
  belongs_to :notable, polymorphic: true
  belongs_to :author_wallet, class_name: "Wallet"
  belongs_to :author_user, class_name: "User", optional: true

  validates :content, presence: true, length: { maximum: 5000 }
end
