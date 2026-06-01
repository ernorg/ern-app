# Be sure to restart your server when you modify this file.

# Configure CORS (Cross-Origin Resource Sharing) for the application.
# This is needed when the frontend is served from a different domain than the backend,
# or when making API requests from external sources (e.g., web3 wallets).

Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    # In production, use ALLOWED_ORIGINS environment variable (comma-separated)
    # Example: ALLOWED_ORIGINS=https://ern.app,https://www.ern.app
    # If not set, no origins will be allowed (secure default)
    if Rails.env.production?
      origins ENV.fetch("ALLOWED_ORIGINS", "").split(",").map(&:strip).reject(&:empty?)
    else
      origins { |origin, _env| true }
    end

    resource "*",
      headers: :any,
      methods: %i[get post put patch delete options head],
      credentials: true,
      expose: %w[Authorization Content-Type]
  end
end
