# frozen_string_literal: true

# == Schema Information
#
# Table name: roles
# Database name: primary
#
#  id          :bigint           not null, primary key
#  description :string
#  name        :string           not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#
# Indexes
#
#  index_roles_on_name  (name) UNIQUE
#

class Role < ApplicationRecord
  ADMIN = "admin"
  MEMBER = "member"
  COPYWRITER = "copywriter"
  DEPLOYER = "deployer"
  KNOWN_ROLES = [ADMIN, MEMBER, COPYWRITER, DEPLOYER].freeze

  has_many :user_roles, dependent: :destroy
  has_many :users, through: :user_roles

  validates :name, presence: true, uniqueness: true

  def self.description_for(role_name)
    case role_name
    when ADMIN
      "Admin access"
    when MEMBER
      "Member access"
    when COPYWRITER
      "Copywriter access"
    when DEPLOYER
      "Contract deployer access"
    end
  end
end
