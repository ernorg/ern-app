# frozen_string_literal: true

module Paginatable
  extend ActiveSupport::Concern

  PER_PAGE = 20

  private

  def pagination_props(collection)
    {
      current_page: collection.current_page,
      total_pages: collection.total_pages,
      total_count: collection.total_entries,
      per_page: collection.per_page
    }
  end
end
