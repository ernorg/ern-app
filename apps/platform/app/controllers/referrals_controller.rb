# frozen_string_literal: true

class ReferralsController < ApplicationController
  def show
    referral_code = referral_params[:code]
    locale = params[:locale].to_s.strip.downcase
    locale = nil unless Translatable::NON_DEFAULT_LOCALE_CODES.include?(locale)

    if referral_code.present? && Wallet.exists?(referral_code:)
      cookies[:referral_code] = {
        value: referral_code,
        expires: Referral.cookie_max_age.from_now,
        httponly: true
      }
    end

    redirect_to root_path(locale:)
  end

  private

  def referral_params
    params.permit(:code)
  end
end
