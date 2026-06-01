# frozen_string_literal: true

class Admin::RewardAllocationsController < Admin::BaseController
  def index
    allocations = RewardAllocation.order(created_at: :desc, block_number: :desc)

    # Apply status filter if provided
    if params[:status].present? && RewardAllocation::STATUSES.include?(params[:status])
      allocations = allocations.where(status: params[:status])
    end

    allocations = allocations.paginate(page: params[:page], per_page: PER_PAGE)

    render inertia: "admin/reward-contract/allocations", props: {
      allocations: allocations.map { |allocation| allocation_json(allocation) },
      pagination: pagination_props(allocations),
      status_filter: params[:status] || "",
      next_scheduled_at: next_scheduled_allocation_time,
      can_allocate_now: can_allocate_now?,
      min_interval_hours: Config.get_int("reward_allocation_min_interval_hours", default: 168),
      unallocated_rewards_count: ReferralReward.unallocated.count,
      explorer_url_base: explorer_url_base,
      chain_id: chain_id
    }
  end

  def explorer_url_base
    Config.get("explorer_url_base", default: "https://etherscan.io")
  end

  def chain_id
    Config.get("chain_id", default: "42161")
  end

  def create
    # Manual trigger - bypasses time window check
    result = AllocateReferralRewardsService.call

    if result.failed?
      redirect_to admin_reward_allocations_path, alert: "Allocation failed: #{result.error}"
    elsif result.data[:message] == "No unallocated rewards"
      redirect_to admin_reward_allocations_path, notice: "No unallocated rewards to process"
    else
      redirect_to admin_reward_allocations_path, notice: "Allocation triggered successfully. TX: #{result.tx_hash}"
    end
  end

  def show
    allocation = RewardAllocation.find(params[:id])

    render inertia: "admin/reward-contract/allocation-detail", props: {
      allocation: allocation_json(allocation)
    }
  end

  def sync
    SyncRewardAllocationsJob.perform_now
    redirect_to admin_reward_allocations_path, notice: "Sync completed successfully"
  rescue StandardError => e
    redirect_to admin_reward_allocations_path, alert: "Sync failed: #{e.message}"
  end

  private

  def allocation_json(allocation)
    {
      id: allocation.id,
      status: allocation.status,
      total_amount: allocation.total_amount,
      allocations_count: allocation.allocations_count,
      allocations_data: allocation.allocations_data,
      transaction_hash: allocation.transaction_hash,
      error_message: allocation.error_message,
      block_number: allocation.block_number,
      submitted_at: allocation.submitted_at,
      confirmed_at: allocation.confirmed_at,
      created_at: allocation.created_at
    }
  end

  def next_scheduled_allocation_time
    # Solid Queue recurring tasks run based on schedule
    # The schedule is "every Sunday at 2am"
    # Calculate next Sunday at 2am
    now = Time.current
    days_until_sunday = (7 - now.wday) % 7
    days_until_sunday = 7 if days_until_sunday.zero? && now.hour >= 2

    next_sunday = now.beginning_of_day + days_until_sunday.days + 2.hours
    next_sunday.iso8601
  end

  def can_allocate_now?
    last_allocation = RewardAllocation.confirmed.order(confirmed_at: :desc).first
    return true unless last_allocation

    min_interval_hours = Config.get_int("reward_allocation_min_interval_hours", default: 168)
    last_allocation.confirmed_at < min_interval_hours.hours.ago
  end

  def admin_reward_allocations_path
    "/admin/reward-contract/allocations"
  end
end
