# Be sure to restart your server when you modify this file.

# Define an application-wide content security policy.
# See the Securing Rails Applications Guide for more information:
# https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.font_src    :self, :data,
                       "https://fonts.gstatic.com",
                       "https://fonts.reown.com",
                       "https://cdn.fontshare.com",
                       "https://cdn.jsdelivr.net"
    policy.img_src     :self, :https, :data, :blob
    policy.object_src  :none
    policy.worker_src  :self, :blob
    policy.base_uri    :self
    # OmniAuth POST can redirect to Google authorization endpoints
    policy.form_action :self, "https://next.ern.app", "https://use.ern.app", "https://accounts.google.com"

    # External stylesheets (Google Fonts, Fontshare, jsDelivr)
    policy.style_src   :self, :unsafe_inline,
                       "https://fonts.googleapis.com",
                       "https://api.fontshare.com",
                       "https://cdn.jsdelivr.net",
                       "https://do.featurebase.app",
                       "https://*.featurebase.app"

    # Frame sources for wallet connections, Turnstile, and embedded tools
    policy.frame_src   :self,
                       "https://challenges.cloudflare.com",
                       "https://verify.walletconnect.com",
                       "https://verify.walletconnect.org",
                       "https://secure.walletconnect.com",
                       "https://secure.walletconnect.org",
                       "https://*.featurebase.app",
                       "https://do.featurebase.app",
                       "https://tools.ern.app",
                       "https://tools-api.ern.app",
                       "https://accounts.google.com"

    # Scripts - use nonces for inline scripts
    # 'strict-dynamic' allows Mission Control Jobs (Turbo) to execute inline scripts
    policy.script_src  :self,
                      :strict_dynamic,
                      "https://challenges.cloudflare.com",
                      "https://do.featurebase.app",
                      # PostHog Analytics (SDK loaded via managed proxy)
                      "https://*.posthog.com"

    # Connect sources for API calls, Web3 RPC, and wallet connections
    policy.connect_src :self,
                       # WalletConnect / Reown AppKit
                       "https://*.walletconnect.com",
                       "wss://*.walletconnect.com",
                       "https://*.walletconnect.org",
                       "wss://*.walletconnect.org",
                       "https://api.web3modal.com",
                       "https://api.web3modal.org",
                       # Coinbase Wallet (via WalletLink)
                       "wss://www.walletlink.org",
                       "https://cca-lite.coinbase.com",
                       # MetaMask SDK
                       "https://metamask-sdk.api.cx.metamask.io",
                       # Symbiosis API
                       "https://api.symbiosis.finance",
                       # Aave
                       "https://api.v3.aave.com/graphql",
                       # Common Ethereum RPC providers
                       "https://cloudflare-eth.com",
                       "https://*.alchemy.com",
                       "wss://*.alchemy.com",
                       "https://*.infura.io",
                       "wss://*.infura.io",
                       "https://mainnet.infura.io",
                       "https://eth.merkle.io",
                       "https://eth.llamarpc.com",
                       "https://rpc.ankr.com",
                       "https://*.publicnode.com",
                      # Cloudflare Turnstile
                      "https://challenges.cloudflare.com",
                      # Featurebase widget
                      "https://*.featurebase.app",
                      "https://do.featurebase.app",
                      "wss://*.featurebase.app",
                      "wss://ws.featurebase.app",
                      # New Relic Browser
                      "https://bam.eu01.nr-data.net",
                      # PostHog Analytics (managed proxy)
                      "https://d.ern.app",
                      # PostHog toolbar
                      "https://*.posthog.com"

    # Allow custom RPC endpoint (e.g. remote Anvil testnet on staging)
    if ENV["VITE_ETH_RPC_URL"].present?
      policy.connect_src(*policy.connect_src, ENV["VITE_ETH_RPC_URL"])
    end

    # Prevent clickjacking
    policy.frame_ancestors :self

    # Development: Allow Vite HMR
    if Rails.env.development?
      policy.script_src(*policy.script_src, :unsafe_eval, "http://#{ViteRuby.config.host_with_port}")
      policy.style_src(*policy.style_src, "http://#{ViteRuby.config.host_with_port}")
      policy.connect_src(*policy.connect_src,
                         "http://127.0.0.1:8545",
                         "http://localhost:8545",
                         "http://#{ViteRuby.config.host_with_port}",
                         "ws://#{ViteRuby.config.host_with_port}")
      policy.form_action(*policy.form_action, :http, :https)
      policy.frame_src(*policy.frame_src, "http://localhost:5000")
    end

    # Report CSP violations to backend for logging
    policy.report_uri "/api/csp-report"
  end

  # Use nonces for inline scripts (more secure than unsafe-inline)
  config.content_security_policy_nonce_generator = ->(request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]

  # Enforce CSP in production/runtime responses
  config.content_security_policy_report_only = false
end
