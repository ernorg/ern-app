# frozen_string_literal: true

class Api::CsrfController < Api::BaseController
  def show
    render json: { csrf_token: form_authenticity_token }, status: :ok
  end
end
