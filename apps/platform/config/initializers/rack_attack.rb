# Be sure to restart your server when you modify this file.

# Configure Rack::Attack to protect against abusive requests
# See https://github.com/rack/rack-attack for documentation

class Rack::Attack
  # Throttle counters must be shared across all Puma workers / instances.
  # :memory_store is per-process, so use Redis when available.
  if Rails.env.test?
    @test_cache_store ||= ActiveSupport::Cache::MemoryStore.new
    self.cache.store = @test_cache_store
  elsif ENV["REDIS_URL"].present?
    self.cache.store = ActiveSupport::Cache::RedisCacheStore.new(url: ENV["REDIS_URL"])
  else
    self.cache.store = Rails.cache
  end

  # Enable logging for blocked/throttled requests
  ActiveSupport::Notifications.subscribe("rack.attack") do |_name, _start, _finish, _request_id, payload|
    req = payload[:request]
    Rails.logger.warn "[Rack::Attack] #{req.env['rack.attack.match_type']} #{req.ip} #{req.request_method} #{req.fullpath}"
  end

  def self.client_ip(req)
    ActionDispatch::Request.new(req.env).remote_ip
  end

  # Asset paths vary by environment (Vite outputs to /vite/, /vite-dev/, /vite-test/)
  ASSET_PATHS = %w[/assets /vite /vite-dev /vite-test].freeze
  DOTFILE_SEGMENT_REGEX = %r{/\.[^/]}

  # unescape_path can yield invalid UTF-8; match? raises ArgumentError on those strings.
  def self.path_contains_dotfile_segment?(path)
    Rack::Utils.unescape_path(path).scrub.match?(DOTFILE_SEGMENT_REGEX)
  end

  def self.asset_request?(path)
    ASSET_PATHS.any? { |prefix| path.start_with?(prefix) }
  end

  ### Throttle Rules ###

  # Baseline throttle for non-asset requests (MCP has its own limits)
  throttle("req/ip", limit: 250, period: 1.minute) do |req|
    client_ip(req) unless asset_request?(req.path) || req.path.start_with?("/mcp")
  end

  # Throttle login attempts by IP
  # Allow 5 requests/minute to OmniAuth entrypoint
  throttle("req/ip/login", limit: 5, period: 1.minute) do |req|
    client_ip(req) if req.post? && req.path == "/auth/google_oauth2"
  end

  # Throttle dashboard/share pages
  throttle("req/ip/dashboard", limit: 60, period: 1.minute) do |req|
    client_ip(req) if req.path.match?(%r{^/(dashboard|share)})
  end

  # Throttle all API requests by IP
  # Allow 60 requests/minute to /api/*
  throttle("req/ip/api", limit: 60, period: 1.minute) do |req|
    client_ip(req) if req.path.start_with?("/api/")
  end

  # Throttle ramp endpoints more strictly
  throttle("req/ip/ramps", limit: 15, period: 1.minute) do |req|
    client_ip(req) if req.post? && req.path.start_with?("/api/ramps/")
  end

  # Throttle bridge page requests
  throttle("req/ip/bridge", limit: 15, period: 1.minute) do |req|
    client_ip(req) if req.post? && req.path.start_with?("/api/bridge/")
  end

  # Throttle POST requests globally
  throttle("req/ip/post", limit: 30, period: 1.minute) do |req|
    client_ip(req) if req.post? && !req.path.start_with?("/mcp")
  end

  # Throttle suspicious request patterns
  throttle("req/ip/suspicious", limit: 10, period: 5.minutes) do |req|
    suspicious_patterns = %r{(union|select|insert|update|delete|drop|exec|script|\.\./|\.\.\\)}i
    client_ip(req) if req.path.match?(suspicious_patterns) || req.query_string.match?(suspicious_patterns)
  end

  # Throttle OAuth callback endpoint more strictly
  throttle("req/ip/oauth_callback", limit: 10, period: 1.minute) do |req|
    client_ip(req) if req.path.match?(%r{\A/auth/[^/]+/callback\z})
  end

  # Throttle admin interface requests by IP
  # Allow 60 requests/minute to /admin*
  throttle("req/ip/admin", limit: 60, period: 1.minute) do |req|
    client_ip(req) if req.path.start_with?("/admin")
  end

  # Throttle public API requests by IP
  # Allow 60 requests/minute to /api/public/*
  throttle("public_api/ip", limit: 60, period: 1.minute) do |req|
    client_ip(req) if req.path.start_with?("/api/public/")
  end

  throttle("public_api/ip/hourly", limit: 500, period: 1.hour) do |req|
    client_ip(req) if req.path.start_with?("/api/public/")
  end

  throttle("public_api/ip/daily", limit: 5_000, period: 1.day) do |req|
    client_ip(req) if req.path.start_with?("/api/public/")
  end

  # Throttle MCP endpoint requests by IP
  throttle("mcp/ip", limit: 30, period: 1.minute) do |req|
    client_ip(req) if req.path.start_with?("/mcp")
  end

  throttle("mcp/ip/hourly", limit: 300, period: 1.hour) do |req|
    client_ip(req) if req.path.start_with?("/mcp")
  end

  ### Block Rules ###

  # Block dotfile paths (/.env, /.git/config, etc.) — Rails treats the dot as a format
  # separator so /.env resolves to the root route with format "env" instead of 404.
  blocklist("block dotfile paths") do |req|
    Rack::Attack.path_contains_dotfile_segment?(req.path)
  end

  # Block requests from known bad IPs
  # You can maintain a list of blocked IPs in your database or environment variable
  # Example: ENV['BLOCKED_IPS'] = "1.2.3.4,5.6.7.8"
  blocklist("block bad IPs") do |req|
    blocked_ips = ENV.fetch("BLOCKED_IPS", "").split(",").map(&:strip).reject(&:empty?)
    blocked_ips.include?(client_ip(req))
  end

  ### Safelist Rules ###

  # Always allow requests from localhost (development/testing), except dotfile paths
  safelist("allow localhost") do |req|
    ip = client_ip(req)
    (%w[127.0.0.1 ::1 localhost].include?(ip) || ip == "::ffff:127.0.0.1") &&
      !Rack::Attack.path_contains_dotfile_segment?(req.path)
  end

  # Allow health check endpoints
  safelist("allow health checks") do |req|
    req.path == "/up" || req.path == "/health"
  end

  ### Custom Response ###

  # Customize the response for blocklisted requests
  self.blocklisted_responder = lambda do |request|
    body = { error: "Access denied. Your request has been blocked." }
    body[:reason] = request.env["rack.attack.matched"] if Rails.env.development?
    [
      403, # status
      { "Content-Type" => "application/json" }, # headers
      [ body.to_json ] # body
    ]
  end

  # Customize the response for throttled requests
  self.throttled_responder = lambda do |request|
    match_data = request.env["rack.attack.match_data"]
    period = match_data&.dig(:period) || 60
    retry_after = period - (Time.now.to_i % period)
    body = { error: "Too many requests. Please try again later.", retry_after: retry_after.to_s }
    body[:reason] = request.env["rack.attack.matched"] if Rails.env.development?
    [
      429, # status
      {
        "Content-Type" => "application/json",
        "Retry-After" => retry_after.to_s
      }, # headers
      [ body.to_json ] # body
    ]
  end
end

# Enable Rack::Attack
Rails.application.config.middleware.use Rack::Attack
