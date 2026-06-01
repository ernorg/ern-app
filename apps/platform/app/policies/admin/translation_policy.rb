# frozen_string_literal: true

class Admin::TranslationPolicy < AdminPolicy
  def index?
    access?
  end

  def update?
    admin? || copywriter?
  end

  def destroy_key?
    admin? || copywriter?
  end

  def translate?
    admin? || copywriter?
  end

  def translate_status?
    admin? || copywriter?
  end
end
