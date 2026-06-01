# frozen_string_literal: true

# Include this concern in any model that should support admin notes.
#
# Usage:
#   class Contract < ApplicationRecord
#     include Notable
#   end
#
# This adds:
#   - has_many :notes (polymorphic association)
#
# Don't forget to add routes and update Admin::NotesController#find_notable
# when adding notes to a new model.
module Notable
  extend ActiveSupport::Concern

  included do
    has_many :notes, as: :notable, dependent: :destroy
  end
end
