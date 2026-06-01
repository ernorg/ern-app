# frozen_string_literal: true

class Admin::TestnetPolicy < AdminPolicy
  def index?
    admin?
  end
end
