class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
  helper_method :current_user

  EXCHANGE_RATES_CACHE_KEY = "alchemy_exchange_rates"
  EXCHANGE_RATES_FALLBACK_KEY = "alchemy_exchange_rates_fallback"

  # Handle CSRF token errors with JSON response
  protect_from_forgery with: :exception

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end

  def current_wallet
    @current_wallet ||= Wallet.find_by(id: session[:wallet_id])
  end

  private

  # Fetch live exchange rates for supported tokens (wBTC, USDC, USDT).
  # Returns a hash like { "wBTC" => 105000.0, "USDC" => 1.0, "USDT" => 1.0 }
  # Defined here (instead of InertiaController) because API and Inertia controllers both
  # need this method through the shared ApplicationController inheritance tree.
  # Cached using the exchange_price_cache_ttl_in_seconds Config value.
  # On API failure, returns the last known good values from the fallback cache.
  def exchange_rates
    ttl = Config.get("exchange_price_cache_ttl_in_seconds", default: "60").to_i.seconds
    Rails.cache.fetch(EXCHANGE_RATES_CACHE_KEY, expires_in: ttl) do
      rates = AlchemyPricesClient.new.exchange_rates
      # Map Alchemy symbols to frontend token symbols (WBTC -> wBTC)
      mapped_rates = {
        "wBTC" => rates["WBTC"],
        "USDC" => rates["USDC"],
        "USDT" => rates["USDT"]
      }
      # Store as fallback for future API failures (no expiration)
      Rails.cache.write(EXCHANGE_RATES_FALLBACK_KEY, mapped_rates)
      mapped_rates
    end
  rescue AlchemyPricesClient::ApiError => e
    Rails.logger.error("Failed to fetch exchange rates: #{e.message}")
    # Return last known good values and store in cache to avoid repeated API calls
    fallback = Rails.cache.read(EXCHANGE_RATES_FALLBACK_KEY) || {}
    Rails.cache.write(EXCHANGE_RATES_CACHE_KEY, fallback, expires_in: ttl) if fallback.present?
    fallback
  end
end
