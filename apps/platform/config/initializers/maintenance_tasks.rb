# frozen_string_literal: true

# Disable New Relic Browser monitoring for maintenance_tasks pages
# (the gem sets its own restrictive CSP that blocks New Relic)
Rails.application.config.after_initialize do
  MaintenanceTasks::ApplicationController.class_eval do
    newrelic_ignore_enduser
  end
end
