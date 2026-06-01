# frozen_string_literal: true

module Maintenance
  # One-off task to re-save existing Identity rows so that plaintext
  # access_token / refresh_token values are transparently encrypted
  # by ActiveRecord::Encryption.
  #
  # Safe to run multiple times — already-encrypted values are left untouched.
  class EncryptIdentityTokensTask < MaintenanceTasks::Task
    def collection
      Identity.where.not(access_token: nil).or(Identity.where.not(refresh_token: nil))
    end

    def process(identity)
      identity.encrypt
    end
  end
end
