# frozen_string_literal: true

class Api::TransactionsController < Api::BaseController
  before_action :require_wallet

  # GET /api/transactions
  # Params:
  #   - address: wallet address (required)
  #   - contract_address: optional vault contract (must be a known Contract); filters events to that vault
  #   - limit: max results per page (default 4, max 15)
  #   - offset: pagination offset (default 0)
  def index
    raw_limit = params.fetch(:limit, 4)
    raw_offset = params.fetch(:offset, 0)

    unless valid_integer_param?(raw_limit) && valid_integer_param?(raw_offset)
      return render json: { error: "limit and offset must be integers" }, status: :bad_request
    end

    limit = raw_limit.to_i.clamp(1, 15)
    offset = [ raw_offset.to_i, 0 ].max

    # Get all active vault contract addresses from DB
    vault_addresses = Contract.addresses

    contract_filter = params[:contract_address].presence&.to_s&.downcase
    if contract_filter && !vault_addresses.include?(contract_filter)
      return render json: { error: "Unknown contract address" }, status: :bad_request
    end

    # Base query for user's deposit/withdraw/reward-claim events across V1 + V2.
    base_query = ContractEvent
      .where(contract_address: vault_addresses)
      .where(
        event_name: [
          ContractEvent::DEPOSIT,
          ContractEvent::WITHDRAW,
          ContractEvent::YIELD_CLAIMED,
          ContractEvent::V2_DEPOSIT,
          ContractEvent::V2_WITHDRAW,
          ContractEvent::REWARDS_CLAIMED
        ]
      )
      .where("LOWER(owner_address) = ?", current_wallet.address.downcase)

    base_query = base_query.where("LOWER(contract_address) = ?", contract_filter) if contract_filter

    total_count = base_query.count

    events = base_query
      .recent
      .offset(offset)
      .limit(limit)

    contracts_by_address = Contract.all.each_with_object({}) do |c, h|
      addr = Contract.safe_address(c)
      h[addr] = c if addr
    end

    transactions = events.map do |event|
      contract = contracts_by_address[event.contract_address.downcase]
      reward_claim_event = [ ContractEvent::YIELD_CLAIMED, ContractEvent::REWARDS_CLAIMED ].include?(event.event_name)
      asset = reward_claim_event ? "wBTC" : contract&.underlying_asset || "USDC"
      decimals = reward_claim_event ? 8 : (contract&.decimals || 6)

      tx = {
        id: "#{event.event_name.underscore}-#{event.transaction_hash}-#{event.log_index}",
        type: event_type(event.event_name),
        amount: format_amount(event.amount, decimals),
        asset:,
        date: event.block_timestamp&.iso8601,
        tx_hash: event.transaction_hash
      }

      if event.event_name == ContractEvent::WITHDRAW
        fee = event.args["fee"]&.to_i
        tx[:fee] = format_amount(fee, decimals) if fee&.positive?
      end

      tx
    end

    render json: {
      transactions:,
      total_count:
    }
  end

  private

  def valid_integer_param?(value)
    return true if value.is_a?(Integer)

    value.to_s.match?(/\A-?\d+\z/)
  end

  def event_type(event_name)
    case event_name
    when ContractEvent::DEPOSIT, ContractEvent::V2_DEPOSIT then "deposit"
    when ContractEvent::WITHDRAW, ContractEvent::V2_WITHDRAW then "withdraw"
    when ContractEvent::YIELD_CLAIMED, ContractEvent::REWARDS_CLAIMED then "yield_claimed"
    else "unknown"
    end
  end

  def format_amount(amount_wei, decimals)
    return 0.0 if amount_wei.nil?

    (amount_wei.to_f / (10**decimals)).round(decimals)
  end
end
