# frozen_string_literal: true

class Admin::ContractPolicy < AdminPolicy
  def index?
    admin? || deployer?
  end

  def show?
    admin? || deployer?
  end

  def create?
    deployer?
  end

  def new?
    deployer?
  end

  def create_draft?
    create?
  end

  def save_draft_parameters?
    create?
  end

  def save_draft_providers?
    create?
  end

  def finalize_deployment?
    create?
  end

  def update?
    admin? || deployer?
  end

  def manage?
    admin? || deployer?
  end

  def poll?
    admin? || deployer?
  end

  def destroy?
    admin? || deployer?
  end

  def activate?
    admin? || deployer?
  end

  private

  def deployer?
    user&.deployer_role?
  end
end
