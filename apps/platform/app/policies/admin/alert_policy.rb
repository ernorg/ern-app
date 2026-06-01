# frozen_string_literal: true

class Admin::AlertPolicy < AdminPolicy
  def index?
    admin?
  end
end
