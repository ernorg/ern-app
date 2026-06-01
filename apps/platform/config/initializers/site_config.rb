# frozen_string_literal: true

# Site configuration for SEO, meta tags, and OG images.
# URLs are loaded from environment variables to support different environments.
Rails.application.config.site = {
  name: "Ern",
  tagline: "Accumulate BTC with 100% principal protection",
  description: "A non-custodial protocol designed to turn stablecoin yield into long-term Bitcoin accumulation. Stable capital. Bitcoin accumulation. A hedge for the future.",
  url: ENV.fetch("APP_URL", "https://use.ern.app"),
  marketing_url: ENV.fetch("MARKETING_URL", "https://web.ern.app"),
  twitter: "@ern_app",
  keywords: [
    "stablecoins earning Bitcoin",
    "Bitcoin yield daily",
    "earn Bitcoin with stablecoins",
    "non-custodial Bitcoin yield",
    "DeFi",
    "yield",
    "stablecoins",
    "Bitcoin",
    "USDC",
    "USDT",
    "Aave",
    "crypto yield"
  ]
}.freeze
