# frozen_string_literal: true

# == Schema Information
#
# Table name: translations
# Database name: primary
#
#  id         :bigint           not null, primary key
#  key        :text             not null
#  locale     :text             not null
#  updated_by :text
#  value      :text             default(""), not null
#  updated_at :datetime         not null
#
# Indexes
#
#  translations_key_idx            (key)
#  translations_key_locale_unique  (key,locale) UNIQUE
#  translations_locale_idx         (locale)
#
class Translation < ApplicationRecord
  validates :key, presence: true
  validates :locale, presence: true
  validates :value, length: { maximum: 20_000 }
  validates :key, uniqueness: { scope: :locale }

  scope :for_locale, ->(locale) { where(locale:) }
  scope :english, -> { for_locale("en") }
end
