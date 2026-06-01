# frozen_string_literal: true

class Admin::ReferralsController < Admin::BaseController
  def index
    referrals = Referral.includes(:wallet, :referred_by_wallet)
                        .order(created_at: :desc)
                        .paginate(page: params[:page], per_page: PER_PAGE)

    render inertia: "admin/referrals", props: {
      referrals: referrals.as_json(
        only: [ :id, :referral_code, :locked, :expired_at, :created_at ],
        include: {
          wallet: { only: [ :id, :address ] },
          referred_by_wallet: { only: [ :id, :address ] }
        }
      ),
      pagination: pagination_props(referrals)
    }
  end
end
