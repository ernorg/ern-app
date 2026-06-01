# frozen_string_literal: true

class Admin::UserPolicy < AdminPolicy
  def index?
    admin?
  end

  def show?
    admin? || own_record?
  end

  private

  def own_record?
    user.present? && record.is_a?(User) && user.id == record.id
  end
end
