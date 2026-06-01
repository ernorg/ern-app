# frozen_string_literal: true

class Admin::AuditPolicy < AdminPolicy
  def index?
    admin?
  end
end
