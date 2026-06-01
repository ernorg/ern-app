# frozen_string_literal: true

# == Schema Information
#
# Table name: invalidation_events
# Database name: primary
#
#  id                     :bigint           not null, primary key
#  attempts               :integer          default(0), not null
#  delivered_at           :datetime
#  locale                 :text             not null
#  marketing_attempts     :integer          default(0), not null
#  marketing_delivered_at :datetime
#  created_at             :datetime         not null
#
# Indexes
#
#  invalidation_events_pending_idx  (delivered_at) WHERE (delivered_at IS NULL)
#
class InvalidationEvent < ApplicationRecord
  validates :locale, presence: true

  scope :pending, -> { where(marketing_delivered_at: nil) }
  scope :retryable, -> { pending.where("marketing_attempts < ?", 10) }

  def due_for_retry?
    Time.current >= created_at + cumulative_backoff
  end

  private

  def cumulative_backoff
    (0...marketing_attempts).sum { |attempt| [2**attempt * 5, 300].min.seconds }
  end
end
