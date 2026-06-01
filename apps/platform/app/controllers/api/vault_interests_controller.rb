# frozen_string_literal: true

class Api::VaultInterestsController < Api::BaseController
  def create
    contract = Contract.coming_soon.find_by!(slug: vault_interest_params[:contract_slug])

    interest = contract.vault_interests.find_or_initialize_by(
      email: vault_interest_params[:email]&.strip&.downcase
    )

    if interest.new_record?
      interest.save!
      render json: { subscribed: true }, status: :created
    else
      render json: { subscribed: true }, status: :ok
    end
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Vault not found" }, status: :not_found
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.first }, status: :unprocessable_entity
  end

  private

  def vault_interest_params
    params.permit(:email, :contract_slug)
  end
end
