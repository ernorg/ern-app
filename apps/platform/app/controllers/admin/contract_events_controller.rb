# frozen_string_literal: true

class Admin::ContractEventsController < Admin::BaseController
  def index
    events = ContractEvent.recent

    # Apply event type filter
    if params[:event_type].present?
      events = events.by_event(params[:event_type])
    end

    # Apply processed filter
    case params[:status]
    when "processed"
      events = events.processed
    when "unprocessed"
      events = events.unprocessed
    end

    # Apply search filter (transaction hash or user address)
    if params[:search].present?
      search_term = params[:search].strip.downcase
      events = events.where(
        "LOWER(transaction_hash) LIKE ? OR owner_address ILIKE ?",
        "%#{search_term}%",
        "%#{search_term}%"
      )
    end

    events = events.paginate(page: params[:page], per_page: PER_PAGE)

    contracts = Contract.active
    # Get the minimum last_indexed_block across all contracts (shows how far behind we are)
    last_indexed_block = contracts.map(&:last_indexed_block).min || 0

    render inertia: "admin/events", props: {
      events: events.as_json(
        only: [ :id, :event_name, :transaction_hash, :block_number, :block_timestamp, :args, :processed_at, :created_at, :contract_address ]
      ),
      pagination: pagination_props(events),
      search: params[:search] || "",
      event_type: params[:event_type] || "",
      status: params[:status] || "",
      event_types: ContractEvent::ALL_EVENTS,
      last_indexed_block:,
      contracts: contracts.as_json(only: [ :id, :name, :last_indexed_block ], methods: [ :address ])
    }
  end
end
