# frozen_string_literal: true

class Admin::ConfigPolicy < AdminPolicy
  def index?
    admin?
  end

  def show?
    admin?
  end
end
