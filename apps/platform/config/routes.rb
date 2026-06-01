require_relative "../lib/admin_constraint"

Rails.application.routes.draw do
  locale_constraint = Regexp.union(Locales::NON_DEFAULT_LOCALE_CODES)

  if Rails.env.development? || Rails.env.test?
    # Redirect to localhost from 127.0.0.1 to use same IP address with Vite server
    constraints(host: "127.0.0.1") do
      get "(*path)", to: redirect { |params, req|
        query = req.query_string.present? ? "?#{req.query_string}" : ""
        "#{req.protocol}localhost:#{req.port}/#{params[:path]}#{query}"
      }
    end
  end

  # Normalize default locale-prefixed URLs to canonical unprefixed URLs
  get "en(/*path)", to: redirect { |params, req|
    canonical_path = params[:path].present? ? "/#{params[:path]}" : "/"
    query = req.query_string.present? ? "?#{req.query_string}" : ""
    "#{canonical_path}#{query}"
  }

  # SEO: Serve llms.txt for AI crawlers (proxied from marketing site)
  get "llms.txt", to: "llms#show"

  scope "(:locale)", locale: locale_constraint do
    root "dashboard#index"
    get "dashboard", to: "dashboard#index"
    get "vaults", to: "vaults#index"
    get "vaults/:slug", to: "vaults#show", as: :vault
    get "portfolio", to: "portfolio#index"
    get "swaps", to: "swaps#index"
    get "share", to: "share#index"
    get "r/:code", to: "referrals#show", as: :referral
  end

  # Mount admin engines behind authentication
  constraints AdminConstraint.new do
    # Mount Mission Control Jobs UI for job monitoring (admin only)
    mount MissionControl::Jobs::Engine, at: "/admin/jobs"

    # Mount MaintenanceTasks UI for running maintenance tasks (admin only)
    mount MaintenanceTasks::Engine, at: "/admin/maintenance_tasks"
  end

  # OmniAuth callbacks
  get "auth/:provider/callback", to: "sessions#create", as: :omniauth_callback
  get "auth/failure", to: "sessions#failure"

  scope :admin do
    get "login", to: "admin/login#index", as: :admin_login
    get "", to: "admin/stats#index"
    get "stats", to: "admin/stats#index", as: :admin_stats
    get "wallets", to: "admin/wallets#index"
    get "wallets/:id", to: "admin/wallets#show", as: :admin_wallet
    post "wallets/:wallet_id/notes", to: "admin/notes#create", as: :admin_wallet_notes, defaults: { notable_type: "Wallet" }
    delete "wallets/:wallet_id/notes/:id", to: "admin/notes#destroy", as: :admin_wallet_note, defaults: { notable_type: "Wallet" }
    get "referrals", to: "admin/referrals#index"
    get "referral-rewards", to: "admin/referral_rewards#index"
    get "configs", to: "admin/configs#index"
    get "configs/:id", to: "admin/configs#show", as: :admin_config
    patch "configs/:id", to: "admin/configs#update"
    delete "configs/:id", to: "admin/configs#destroy"
    get "team", to: "admin/users#index"
    get "team/:id", to: "admin/users#show", as: :admin_user
    get "alerts", to: "admin/alerts#index"
    post "team/:id/add_role", to: "admin/users#add_role", as: :admin_user_add_role
    delete "team/:id/remove_role", to: "admin/users#remove_role", as: :admin_user_remove_role
    patch "team/:id/alert-subscriptions", to: "admin/users#update_alert_subscriptions", as: :admin_user_alert_subscriptions
    get "audit", to: "admin/audit#index"
    get "testnet", to: "admin/testnet#index"
    post "testnet/fund-wallet", to: "admin/testnet#fund_wallet", as: :admin_testnet_fund_wallet
    post "testnet/fund-eth", to: "admin/testnet#fund_eth", as: :admin_testnet_fund_eth
    post "testnet/simulate-yield", to: "admin/testnet#simulate_yield", as: :admin_testnet_simulate_yield
    get "translations", to: "admin/translations#index"
    put "translations", to: "admin/translations#update"
    delete "translations/keys/:key", to: "admin/translations#destroy_key", key: /[^\/]+/
    post "translations/translate", to: "admin/translations#translate"
    get "translations/translate/:task_id", to: "admin/translations#translate_status"

    post "integrations/telegram/link-token", to: "admin/integrations#create_telegram_link"
    delete "integrations/telegram", to: "admin/integrations#destroy_telegram"
    delete "integrations/linear", to: "admin/integrations#destroy_linear"
    patch "profile", to: "admin/integrations#update_profile"

    get "contracts", to: "admin/contracts#index"
    get "contracts/new", to: "admin/contracts#new", as: :new_admin_contract
    post "contracts", to: "admin/contracts#create"
    post "contracts/draft", to: "admin/contracts#create_draft"
    get "contracts/:id", to: "admin/contracts#show", as: :admin_contract
    patch "contracts/:id", to: "admin/contracts#update"
    patch "contracts/:id/wizard/parameters", to: "admin/contracts#save_draft_parameters"
    patch "contracts/:id/wizard/providers", to: "admin/contracts#save_draft_providers"
    patch "contracts/:id/wizard/deployment-progress", to: "admin/contracts#save_deployment_progress"
    patch "contracts/:id/wizard/finalize", to: "admin/contracts#finalize_deployment"
    patch "contracts/:id/activate", to: "admin/contracts#activate", as: :admin_contract_activate
    patch "contracts/:id/deactivate", to: "admin/contracts#deactivate", as: :admin_contract_deactivate
    patch "contracts/:id/toggle-deprecated", to: "admin/contracts#toggle_deprecated", as: :admin_contract_toggle_deprecated
    delete "contracts/:id", to: "admin/contracts#destroy"
    get "contracts/:id/manage", to: "admin/contracts#manage", as: :admin_contract_manage
    post "contracts/:id/poll", to: "admin/contracts#poll", as: :admin_contract_poll
    post "contracts/:id/harvest", to: "admin/contracts#harvest", as: :admin_contract_harvest
    post "contracts/destroy-harvests-and-events", to: "admin/contracts#destroy_harvests_and_events", as: :admin_destroy_harvests_and_events
    get "events", to: "admin/contract_events#index"
    get "contract/harvests", to: "admin/harvests#index", as: :admin_harvests
    get "contract/harvests/:id", to: "admin/harvests#show", as: :admin_harvest
    get "reward-contract/allocations", to: "admin/reward_allocations#index"
    get "reward-contract/allocations/:id", to: "admin/reward_allocations#show", as: :admin_reward_allocation
    post "reward-contract/allocations", to: "admin/reward_allocations#create"
    post "reward-contract/allocations/sync", to: "admin/reward_allocations#sync"
    post "contract/harvests/trigger", to: "admin/harvests#trigger", as: :admin_harvests_trigger
    post "contract/harvests/sync", to: "admin/harvests#sync", as: :admin_harvests_sync
    post "contract/harvests/:id/recalculate-referral-rewards", to: "admin/harvests#recalculate_referral_rewards", as: :admin_harvest_recalculate_referral_rewards
  end

  # Canonical logout endpoint
  post "logout", to: "sessions#destroy"

  namespace :api do
    resources :wallets, only: [ :create ]
    delete "wallets", to: "wallets#destroy"
    post "wallets/disconnect", to: "wallets#destroy"

    get "csrf", to: "csrf#show"

    # Transaction history from indexed events
    get "transactions", to: "transactions#index"

    # Lifetime earnings filtered by period
    get "earnings", to: "earnings#show"

    # On/off-ramp: quotes aggregates all providers; the rest are per-provider
    post "ramps/quotes", to: "ramps#quotes"
    post "ramps/checkout", to: "ramps#checkout"
    post "ramps/limits", to: "ramps#limits"
    post "ramps/badges", to: "ramps#badges"
    post "ramps/countries", to: "ramps#countries"
    post "ramps/payment_methods", to: "ramps#payment_methods"
    post "ramps/verify_transaction", to: "ramps#verify_transaction"

    # Bridge quotes (aggregates all bridge providers)
    namespace :bridge do
      post "quotes", to: "quotes#create"
    end

    post "vault_interests", to: "vault_interests#create"

    # CSP violation reports
    post "csp-report", to: "csp_reports#create"

    # Internal APIs (bot, CI)
    namespace :internal do
      post "integrations/telegram/claim", to: "bot#telegram_claim"
      post "integrations/telegram/by-email", to: "bot#telegram_by_email"
      get "bot/authorization/:telegram_user_id", to: "bot#authorization"
      post "translations/sync", to: "jobs#sync_translations"
      post "translations/upsert", to: "jobs#translations_upsert"
      get "translations", to: "translations#show"
    end

    # External webhooks
    namespace :webhooks do
      post "alchemy", to: "alchemy#create"
      post "cms/content-updated", to: "cms#content_updated"
      post "cms/backfill-translations", to: "cms#backfill_translations"
      post "translate", to: "cms#translate"
    end

    # Public API — protocol info, vaults, docs
    namespace :public do
      namespace :v1 do
        get :protocol, to: "protocol#show"
        get :docs, to: "docs#show"
        get :openapi, to: "docs#openapi"
        resources :vaults, only: [:index, :show], param: :slug, controller: "contracts" do
          member do
            get :growth_curve
          end
        end
      end
    end
  end

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  # get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"

  # Test-only route for system test authentication
  if Rails.env.test?
    get "test/login", to: "test_sessions#create", as: :test_login
  end
end
