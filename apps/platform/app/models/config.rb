# == Schema Information
#
# Table name: configs
# Database name: primary
#
#  id              :bigint           not null, primary key
#  description     :string
#  name            :string           not null
#  possible_values :text             default([]), is an Array
#  tag             :string
#  value           :string           not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#
# Indexes
#
#  index_configs_on_name  (name) UNIQUE
#  index_configs_on_tag   (tag)
#

# frozen_string_literal: true

class Config < ApplicationRecord
  CACHE_KEY_PREFIX = "config/"
  DEFAULT_CACHE_TTL = 1.day.to_i

  has_paper_trail

  validates :name, presence: true, uniqueness: true
  validates :value, presence: true
  validate :value_in_possible_values, if: -> { possible_values.present? && possible_values.any? }

  after_commit :invalidate_cache

  def self.get(name, default: nil)
    Rails.cache.fetch(cache_key_for(name), expires_in: cache_ttl) do
      find_by(name:)&.value
    end || default
  end

  def self.get_int(name, default: nil)
    value = get(name)
    value ? value.to_i : default
  end

  def self.get_bool(name, default: false)
    value = get(name)
    return default if value.blank?

    %w[true 1 yes on].include?(value.to_s.downcase)
  end

  def self.cache_key_for(name)
    "#{CACHE_KEY_PREFIX}#{name}"
  end

  def self.invalidate_cache_for(name)
    Rails.cache.delete(cache_key_for(name))
  end

  def self.invalidate_all_cache
    Rails.cache.delete_matched("#{CACHE_KEY_PREFIX}*")
  end

  def self.cache_ttl
    @cache_ttl ||= ENV.fetch("CONFIG_CACHE_TTL", DEFAULT_CACHE_TTL).to_i.seconds
  end

  private

  def invalidate_cache
    self.class.invalidate_cache_for(name)
    # Also invalidate old name if it changed
    self.class.invalidate_cache_for(name_previously_was) if saved_change_to_name?
  end

  def value_in_possible_values
    return if possible_values.blank?

    unless possible_values.include?(value)
      errors.add(:value, "must be one of: #{possible_values.join(', ')}")
    end
  end
end
