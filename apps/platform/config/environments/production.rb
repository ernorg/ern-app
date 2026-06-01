require "active_support/core_ext/integer/time"
require "ipaddr"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Require SECRET_KEY_BASE from ENV in production
  config.secret_key_base = ENV.fetch("SECRET_KEY_BASE")

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.enabled = true
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  config.assume_ssl = true

  # Cloudflare's IP ranges are configured as trusted proxies by the `cloudflare-rails` gem,
  # which also patches `Rack::Request#ip` (not just `ActionDispatch::Request#remote_ip`) and
  # verifies the originating connection actually comes from a Cloudflare edge before trusting
  # `X-Forwarded-For` / `CF-Connecting-IP`.
  # Additional upstream proxies/load balancers can be appended via TRUSTED_PROXY_CIDRS (comma-separated).
  extra_proxy_cidrs = ENV.fetch("TRUSTED_PROXY_CIDRS", "").split(",").map(&:strip).reject(&:empty?)
  if extra_proxy_cidrs.any?
    config.action_dispatch.trusted_proxies = extra_proxy_cidrs.map { |cidr| IPAddr.new(cidr) }
  end

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true
  config.ssl_options = { hsts: { subdomains: true, preload: true, expires: 2.years } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Use in-process memory cache store.
  config.cache_store = :memory_store

  # Disable response-time header to avoid exposing request timing details.
  config.middleware.delete Rack::Runtime

  # Use Solid Queue for background jobs
  config.active_job.queue_adapter = :solid_queue
  config.solid_queue.connects_to = { database: { writing: :queue } }

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # Add allowed hosts via ALLOWED_HOSTS env var (comma-separated) or defaults below
  config.hosts = ENV.fetch("ALLOWED_HOSTS", "ern.app").split(",").map(&:strip)

  # Skip DNS rebinding protection for health check endpoints (used by load balancers)
  config.host_authorization = { exclude: ->(request) { request.path == "/up" || request.path == "/health" } }
end
