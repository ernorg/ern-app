# frozen_string_literal: true

# Authorization is only used inside the admin namespace for now.
class AdminPolicy
  attr_reader :user, :record

  def initialize(user, record)
    @user = user
    @record = record
  end

  def index?
    access?
  end

  def show?
    access?
  end

  def create?
    admin?
  end

  def new?
    create?
  end

  def update?
    admin?
  end

  def edit?
    update?
  end

  def update_alert_subscriptions?
    admin? || member?
  end

  def destroy?
    admin?
  end

  # Any action not explicitly defined (e.g. custom controller actions like
  # add_role?, sync?, trigger?) defaults to admin-only.
  def respond_to_missing?(method_name, include_private = false)
    method_name.to_s.end_with?("?") || super
  end

  def method_missing(method_name, *args)
    if method_name.to_s.end_with?("?")
      admin?
    else
      super
    end
  end

  private

  def admin?
    user&.admin_role?
  end

  def access?
    user&.has_any_role?
  end

  def copywriter?
    user&.copywriter_role?
  end

  class Scope
    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      raise NoMethodError, "You must define #resolve in #{self.class}"
    end

    private

    attr_reader :user, :scope
  end
end
