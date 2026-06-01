# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_04_17_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "alert_deliveries", force: :cascade do |t|
    t.integer "alert_type", null: false
    t.integer "channel", default: 0
    t.bigint "contract_event_id", null: false
    t.datetime "created_at", null: false
    t.datetime "delivered_at"
    t.text "error_message"
    t.integer "status", default: 0, null: false
    t.string "telegram_chat_id"
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["contract_event_id"], name: "index_alert_deliveries_on_contract_event_id"
    t.index ["created_at"], name: "index_alert_deliveries_on_created_at"
    t.index ["status"], name: "index_alert_deliveries_on_status"
    t.index ["telegram_chat_id", "contract_event_id", "alert_type"], name: "index_alert_deliveries_on_tg_chat_event_type", unique: true, where: "(telegram_chat_id IS NOT NULL)"
    t.index ["user_id", "contract_event_id", "alert_type"], name: "index_alert_deliveries_on_user_event_type", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["user_id"], name: "index_alert_deliveries_on_user_id"
  end

  create_table "claims", force: :cascade do |t|
    t.string "amount", null: false
    t.bigint "block_number", null: false
    t.datetime "block_timestamp"
    t.bigint "contract_event_id"
    t.bigint "contract_id", null: false
    t.datetime "created_at", null: false
    t.string "transaction_hash", null: false
    t.datetime "updated_at", null: false
    t.string "wallet_address", null: false
    t.index ["block_timestamp"], name: "index_claims_on_block_timestamp"
    t.index ["contract_event_id"], name: "index_claims_on_contract_event_id", unique: true
    t.index ["contract_id", "wallet_address"], name: "index_claims_on_contract_id_and_wallet_address"
    t.index ["contract_id"], name: "index_claims_on_contract_id"
    t.index ["transaction_hash", "contract_id"], name: "index_claims_on_transaction_hash_and_contract_id"
  end

  create_table "configs", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "description"
    t.string "name", null: false
    t.text "possible_values", default: [], array: true
    t.string "tag"
    t.datetime "updated_at", null: false
    t.string "value", null: false
    t.index ["name"], name: "index_configs_on_name", unique: true
    t.index ["tag"], name: "index_configs_on_tag"
  end

  create_table "contract_events", force: :cascade do |t|
    t.jsonb "args", default: {}
    t.string "block_hash", null: false
    t.bigint "block_number", null: false
    t.datetime "block_timestamp"
    t.string "caller_address"
    t.string "contract_address", null: false
    t.datetime "created_at", null: false
    t.string "event_name", null: false
    t.integer "log_index", null: false
    t.string "owner_address"
    t.datetime "processed_at"
    t.jsonb "raw_data", default: {}
    t.string "transaction_hash", null: false
    t.datetime "updated_at", null: false
    t.index "lower((caller_address)::text)", name: "index_contract_events_on_lower_caller_address"
    t.index "lower((owner_address)::text)", name: "index_contract_events_on_lower_owner_address"
    t.index ["block_number"], name: "index_contract_events_on_block_number"
    t.index ["block_timestamp"], name: "index_contract_events_on_block_timestamp"
    t.index ["contract_address", "event_name", "caller_address"], name: "index_contract_events_on_contract_event_caller"
    t.index ["contract_address"], name: "index_contract_events_on_contract_address"
    t.index ["event_name"], name: "index_contract_events_on_event_name"
    t.index ["processed_at"], name: "index_contract_events_on_processed_at"
    t.index ["transaction_hash", "log_index"], name: "index_contract_events_on_transaction_hash_and_log_index", unique: true
  end

  create_table "contracts", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "address"
    t.integer "contract_version", default: 1, null: false
    t.string "counterparty_asset", default: "BTC", null: false
    t.datetime "created_at", null: false
    t.integer "decimals", default: 6, null: false
    t.jsonb "deployment_progress"
    t.boolean "deprecated", default: false, null: false
    t.datetime "last_harvest_at"
    t.datetime "last_harvest_attempt_at"
    t.bigint "last_indexed_block", default: 0, null: false
    t.datetime "last_polled_at"
    t.string "name", null: false
    t.integer "protocol_fee_bps"
    t.integer "reward_duration"
    t.string "slug"
    t.bigint "start_block", default: 0, null: false
    t.string "total_assets"
    t.string "underlying_asset", null: false
    t.datetime "updated_at", null: false
    t.index "lower((address)::text)", name: "index_contracts_on_lower_address", unique: true, where: "(address IS NOT NULL)"
    t.index ["active"], name: "index_contracts_on_active"
    t.index ["name"], name: "index_contracts_on_name", unique: true
    t.index ["slug"], name: "index_contracts_on_slug", unique: true
    t.index ["underlying_asset"], name: "index_contracts_on_underlying_asset"
  end

  create_table "harvest_wallet_snapshots", force: :cascade do |t|
    t.string "balance", null: false
    t.datetime "created_at", null: false
    t.bigint "harvest_id", null: false
    t.datetime "updated_at", null: false
    t.string "user_rewards"
    t.string "user_yield"
    t.string "wallet_address", null: false
    t.index "lower((wallet_address)::text)", name: "index_harvest_wallet_snapshots_on_lower_wallet_address"
    t.index ["harvest_id", "wallet_address"], name: "index_harvest_wallet_snapshots_unique", unique: true
    t.index ["harvest_id", "wallet_address"], name: "index_hws_on_harvest_wallet_nonzero_balance", where: "((balance)::text <> '0'::text)"
    t.index ["harvest_id"], name: "index_harvest_wallet_snapshots_on_harvest_id"
  end

  create_table "harvests", force: :cascade do |t|
    t.string "block_hash", null: false
    t.bigint "block_number", null: false
    t.datetime "block_timestamp"
    t.string "contract_address", null: false
    t.bigint "contract_event_id"
    t.bigint "contract_id"
    t.integer "contract_version", default: 1, null: false
    t.datetime "created_at", null: false
    t.string "cumulative_reward_per_share"
    t.string "fee_taken", null: false
    t.integer "harvest_fee_bps"
    t.jsonb "harvested_providers", default: []
    t.string "reward_bought", null: false
    t.integer "stream_duration"
    t.string "total_supply"
    t.string "transaction_hash", null: false
    t.string "underlying_yield", null: false
    t.datetime "updated_at", null: false
    t.index ["block_number"], name: "index_harvests_on_block_number"
    t.index ["block_timestamp"], name: "index_harvests_on_block_timestamp"
    t.index ["contract_address"], name: "index_harvests_on_contract_address"
    t.index ["contract_event_id"], name: "index_harvests_on_contract_event_id"
    t.index ["contract_id"], name: "index_harvests_on_contract_id"
    t.index ["created_at"], name: "index_harvests_on_created_at"
    t.index ["transaction_hash"], name: "index_harvests_on_transaction_hash", unique: true
  end

  create_table "identities", force: :cascade do |t|
    t.text "access_token"
    t.string "avatar_url"
    t.datetime "created_at", null: false
    t.string "email"
    t.string "name"
    t.string "provider", null: false
    t.text "refresh_token"
    t.datetime "token_expires_at"
    t.string "uid", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["provider", "uid"], name: "index_identities_on_provider_and_uid", unique: true
    t.index ["user_id", "provider"], name: "index_identities_on_user_id_and_provider", unique: true
    t.index ["user_id"], name: "index_identities_on_user_id"
  end

  create_table "invalidation_events", force: :cascade do |t|
    t.integer "attempts", default: 0, null: false
    t.datetime "created_at", precision: nil, default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.datetime "delivered_at", precision: nil
    t.text "locale", null: false
    t.integer "marketing_attempts", default: 0, null: false
    t.datetime "marketing_delivered_at", precision: nil
    t.index ["delivered_at"], name: "invalidation_events_pending_idx", where: "(delivered_at IS NULL)"
  end

  create_table "maintenance_tasks_runs", force: :cascade do |t|
    t.text "arguments"
    t.text "backtrace"
    t.datetime "created_at", null: false
    t.string "cursor"
    t.datetime "ended_at"
    t.string "error_class"
    t.string "error_message"
    t.string "job_id"
    t.integer "lock_version", default: 0, null: false
    t.text "metadata"
    t.datetime "started_at"
    t.string "status", default: "enqueued", null: false
    t.string "task_name", null: false
    t.bigint "tick_count", default: 0, null: false
    t.bigint "tick_total"
    t.float "time_running", default: 0.0, null: false
    t.datetime "updated_at", null: false
    t.index ["task_name", "status", "created_at"], name: "index_maintenance_tasks_runs", order: { created_at: :desc }
  end

  create_table "notes", force: :cascade do |t|
    t.bigint "author_user_id"
    t.bigint "author_wallet_id", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.bigint "notable_id", null: false
    t.string "notable_type", null: false
    t.datetime "updated_at", null: false
    t.index ["author_user_id"], name: "index_notes_on_author_user_id"
    t.index ["author_wallet_id"], name: "index_notes_on_author_wallet_id"
    t.index ["notable_type", "notable_id", "created_at"], name: "index_notes_on_notable_type_and_notable_id_and_created_at"
    t.index ["notable_type", "notable_id"], name: "index_notes_on_notable"
  end

  create_table "provider_allocation_snapshots", force: :cascade do |t|
    t.jsonb "allocations", null: false
    t.bigint "contract_id", null: false
    t.datetime "created_at", null: false
    t.datetime "effective_from", null: false
    t.string "source", default: "manual", null: false
    t.datetime "updated_at", null: false
    t.index ["contract_id", "effective_from"], name: "idx_provider_alloc_contract_effective", unique: true
  end

  create_table "referral_rewards", force: :cascade do |t|
    t.string "amount", null: false
    t.bigint "claim_id"
    t.bigint "contract_id"
    t.datetime "created_at", null: false
    t.bigint "harvest_id"
    t.bigint "referred_wallet_id", null: false
    t.bigint "referrer_wallet_id", null: false
    t.bigint "reward_allocation_id"
    t.datetime "updated_at", null: false
    t.index ["claim_id"], name: "index_referral_rewards_on_claim_id", unique: true
    t.index ["contract_id"], name: "index_referral_rewards_on_contract_id"
    t.index ["harvest_id"], name: "index_referral_rewards_on_harvest_id"
    t.index ["referred_wallet_id"], name: "index_referral_rewards_on_referred_wallet_id"
    t.index ["referrer_wallet_id", "harvest_id", "referred_wallet_id"], name: "index_referral_rewards_unique", unique: true
    t.index ["referrer_wallet_id"], name: "index_referral_rewards_on_referrer_wallet_id"
    t.index ["reward_allocation_id"], name: "index_referral_rewards_on_reward_allocation_id"
  end

  create_table "referrals", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expired_at"
    t.boolean "locked", default: false, null: false
    t.string "referral_code", null: false
    t.integer "referred_by_wallet_id"
    t.datetime "updated_at", null: false
    t.integer "wallet_id", null: false
    t.index ["referral_code"], name: "index_referrals_on_referral_code"
    t.index ["referred_by_wallet_id"], name: "index_referrals_on_referred_by_wallet_id"
    t.index ["wallet_id"], name: "index_referrals_on_wallet_id", unique: true
    t.index ["wallet_id"], name: "index_referrals_on_wallet_id_locked", unique: true, where: "(locked = true)"
  end

  create_table "reward_allocations", force: :cascade do |t|
    t.integer "allocations_count", null: false
    t.jsonb "allocations_data", default: {}
    t.bigint "block_number"
    t.datetime "confirmed_at"
    t.datetime "created_at", null: false
    t.text "error_message"
    t.string "status", default: "pending", null: false
    t.datetime "submitted_at"
    t.string "total_amount", null: false
    t.string "transaction_hash"
    t.datetime "updated_at", null: false
    t.index ["block_number"], name: "index_reward_allocations_on_block_number"
    t.index ["status"], name: "index_reward_allocations_on_status"
    t.index ["transaction_hash"], name: "index_reward_allocations_on_transaction_hash", unique: true, where: "(transaction_hash IS NOT NULL)"
  end

  create_table "roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "description"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_roles_on_name", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "telegram_link_tokens", primary_key: "token", id: :string, force: :cascade do |t|
    t.datetime "consumed_at", precision: nil
    t.datetime "created_at", precision: nil, default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.string "created_ip"
    t.datetime "expires_at", precision: nil, null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_telegram_link_tokens_on_user_id"
  end

  create_table "translations", force: :cascade do |t|
    t.text "key", null: false
    t.text "locale", null: false
    t.datetime "updated_at", precision: nil, default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.text "updated_by"
    t.text "value", default: "", null: false
    t.index ["key", "locale"], name: "translations_key_locale_unique", unique: true
    t.index ["key"], name: "translations_key_idx"
    t.index ["locale"], name: "translations_locale_idx"
  end

  create_table "user_roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "role_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["role_id"], name: "index_user_roles_on_role_id"
    t.index ["user_id", "role_id"], name: "index_user_roles_on_user_id_and_role_id", unique: true
    t.index ["user_id"], name: "index_user_roles_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.jsonb "alert_subscriptions", default: [], null: false
    t.string "avatar_url"
    t.datetime "created_at", null: false
    t.string "display_name"
    t.string "email", null: false
    t.string "github_login"
    t.string "last_ip"
    t.datetime "last_sign_in_at"
    t.string "linear_id"
    t.string "linear_name"
    t.string "name"
    t.string "telegram_first_name"
    t.datetime "telegram_synced_at"
    t.string "telegram_user_id"
    t.string "telegram_username"
    t.datetime "updated_at", null: false
    t.string "wallet_address"
    t.index ["alert_subscriptions"], name: "index_users_on_alert_subscriptions", using: :gin
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["telegram_user_id"], name: "index_users_on_telegram_user_id", unique: true
  end

  create_table "vault_interests", force: :cascade do |t|
    t.bigint "contract_id", null: false
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.datetime "updated_at", null: false
    t.index ["contract_id"], name: "index_vault_interests_on_contract_id"
    t.index ["email", "contract_id"], name: "index_vault_interests_on_email_and_contract_id", unique: true
  end

  create_table "versions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at"
    t.string "event", null: false
    t.string "item_id", null: false
    t.string "item_type", null: false
    t.text "object"
    t.text "object_changes"
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  create_table "wallets", force: :cascade do |t|
    t.string "address", null: false
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "first_connected_at"
    t.datetime "last_connect_at"
    t.string "last_ip"
    t.datetime "locked_to_referral_at"
    t.bigint "locked_to_referral_id"
    t.string "message"
    t.datetime "message_generated_at"
    t.string "referral_code", null: false
    t.datetime "updated_at", null: false
    t.index ["address"], name: "index_wallets_on_address", unique: true
    t.index ["locked_to_referral_id"], name: "index_wallets_on_locked_to_referral_id"
    t.index ["referral_code"], name: "index_wallets_on_referral_code", unique: true
  end

  create_table "weekly_contract_snapshots", force: :cascade do |t|
    t.decimal "blended_apy", null: false
    t.bigint "contract_id", null: false
    t.decimal "counterparty_asset_price", null: false
    t.datetime "created_at", null: false
    t.jsonb "provider_allocations", default: [], null: false
    t.jsonb "provider_apys", default: [], null: false
    t.datetime "updated_at", null: false
    t.date "week_start", null: false
    t.index ["contract_id", "week_start"], name: "idx_weekly_contract_snapshots_contract_week", unique: true
    t.index ["contract_id"], name: "index_weekly_contract_snapshots_on_contract_id"
  end

  add_foreign_key "alert_deliveries", "contract_events"
  add_foreign_key "alert_deliveries", "users"
  add_foreign_key "claims", "contract_events"
  add_foreign_key "claims", "contracts"
  add_foreign_key "harvest_wallet_snapshots", "harvests"
  add_foreign_key "harvests", "contract_events"
  add_foreign_key "harvests", "contracts"
  add_foreign_key "identities", "users"
  add_foreign_key "notes", "users", column: "author_user_id"
  add_foreign_key "notes", "wallets", column: "author_wallet_id"
  add_foreign_key "provider_allocation_snapshots", "contracts"
  add_foreign_key "referral_rewards", "claims"
  add_foreign_key "referral_rewards", "contracts"
  add_foreign_key "referral_rewards", "harvests"
  add_foreign_key "referral_rewards", "reward_allocations"
  add_foreign_key "referral_rewards", "wallets", column: "referred_wallet_id"
  add_foreign_key "referral_rewards", "wallets", column: "referrer_wallet_id"
  add_foreign_key "referrals", "wallets"
  add_foreign_key "referrals", "wallets", column: "referred_by_wallet_id"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "telegram_link_tokens", "users"
  add_foreign_key "user_roles", "roles"
  add_foreign_key "user_roles", "users"
  add_foreign_key "vault_interests", "contracts"
  add_foreign_key "wallets", "referrals", column: "locked_to_referral_id"
  add_foreign_key "weekly_contract_snapshots", "contracts"
end
