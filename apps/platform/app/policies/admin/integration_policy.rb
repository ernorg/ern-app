# frozen_string_literal: true

# All actions in IntegrationsController are scoped to current_user — users can
# only link/unlink their own integrations. No record-level check needed here.
class Admin::IntegrationPolicy < AdminPolicy
  def create_telegram_link?
    access?
  end

  def destroy_telegram?
    access?
  end

  def destroy_linear?
    access?
  end

  def update_profile?
    access?
  end
end
