# frozen_string_literal: true

# Include this concern in any model that should support role-based authorization.
#
# Usage:
#   class User < ApplicationRecord
#     include Roleable
#   end
#
# This adds:
#   - has_many :user_roles
#   - has_many :roles (through :user_roles)
#   - Role query helpers: has_role?, admin_role?, member_role?
#   - Role mutation helpers: add_role, remove_role
module Roleable
  extend ActiveSupport::Concern

  included do
    has_many :user_roles, dependent: :destroy
    has_many :roles, through: :user_roles
  end

  def has_role?(role_name)
    roles.exists?(name: role_name)
  end

  def has_any_role?
    roles.any?
  end

  def admin_role?
    has_role?(Role::ADMIN)
  end

  def member_role?
    has_role?(Role::MEMBER)
  end

  def copywriter_role?
    has_role?(Role::COPYWRITER)
  end

  def deployer_role?
    has_role?(Role::DEPLOYER)
  end

  def add_role(role_name)
    normalized_role_name = role_name.to_s.strip.downcase
    return false unless Role::KNOWN_ROLES.include?(normalized_role_name)

    role = Role.find_or_create_by(name: normalized_role_name) do |new_role|
      new_role.description = Role.description_for(normalized_role_name)
    end

    user_roles.find_or_create_by(role:)
  end

  def remove_role(role_name)
    normalized_role_name = role_name.to_s.strip.downcase
    role = Role.find_by(name: normalized_role_name)
    return false unless role

    user_roles.where(role:).destroy_all
  end
end
