export type Metrics = {
	lastDca: {
		date: string;
		usdAmount: number;
		btcPrice: number;
		btcReceived: number;
	};
	earnedBtc: { amount: number; usdValue: number; nextDcaIn: number };
	availableToWithdraw: number;
};

export type ChartPoint = {
	date: string;
	dailyYield: number;
	btcPurchase?: { usd: number; btc: number };
};

export type UserBalance = {
	walletUsdc: number;
	walletUsdt: number;
	depositedUsdc: number;
	depositedUsdt: number;
	earnedWbtc: number;
};

// Translation Types
export interface BrandTranslations {
	name: string;
	tagline: string;
	audited_by_v1: string;
	audited_by_v2: string;
}

export interface NavigationTranslations {
	dashboard: string;
	vaults: string;
	portfolio: string;
	swaps: string;
	buy_sell: string;
	bridge: string;
	share_to_earn: string;
	docs: string;
	connect: string;
	connect_wallet: string;
	wrong_network: string;
}

export interface FooterTranslations {
	copyright: string;
	terms: string;
	privacy: string;
	contact: string;
	documentation: string;
	audit: string;
	github: string;
}

export interface AdminSidebarNavTranslations {
	stats: string;
	wallets: string;
	team: string;
	alerts: string;
	referral_program: string;
	referrals: string;
	rewards: string;
	ern_contracts: string;
	contracts: string;
	events: string;
	harvests: string;
	settings: string;
	configs: string;
	audit: string;
	reward_contract: string;
	allocations: string;
	jobs: string;
	maintenance_tasks: string;
	translations: string;
	testnet: string;
}

export interface AdminSidebarLinksTranslations {
	ern_site: string;
	docs: string;
	github: string;
	cms: string;
	marketing: string;
	dev_docs: string;
}

export interface AdminSidebarTranslations {
	admin_area: string;
	links: AdminSidebarLinksTranslations;
	nav: AdminSidebarNavTranslations;
}

/** Admin-only translations from en.admin.yml */
export interface AdminTranslations {
	admin_sidebar: AdminSidebarTranslations;
}

export interface WelcomeOverlayTranslations {
	title: string;
	description: string;
	terms: string;
	privacy: string;
	conjunction: string;
	launch_app: string;
}

export interface CommonTranslations {
	brand: BrandTranslations;
	navigation: NavigationTranslations;
	footer: FooterTranslations;
	welcome_overlay: WelcomeOverlayTranslations;
	admin_sidebar?: AdminSidebarTranslations;
}

export interface LocaleOption {
	code: string;
	label: string;
}

export interface SharedProps {
	current_locale: string;
	available_locales: LocaleOption[];
	locale_switcher_enabled: boolean;
	ramp_swaps_enabled: boolean;
	ramp_buy_enabled: boolean;
	ramp_sell_enabled: boolean;
	bridge_enabled: boolean;
	user_has_role: boolean;
	marketing_url: string;
	[key: string]: unknown;
}

export interface ToastTranslations {
	deposit_success: string;
	withdraw_success: string;
	claim_success: string;
	approval_success: string;
	transaction_failed: string;
	view_on_explorer: string;
}

export interface ConfirmClaimTranslations {
	title: string;
	description: string;
	confirm: string;
	cancel: string;
	action_deposit: string;
	action_withdraw: string;
}

export interface TransactionTranslations {
	checking: string;
	approve: string;
	confirm_in_wallet: string;
	processing: string;
	deposited: string;
	withdrawn: string;
	claimed: string;
	try_again: string;
	locked_title: string;
	locked_description: string;
	fee_warning_prefix: string;
	fee_warning_suffix: string;
	proceed_with_fee: string;
	withdraw_free_in: string;
	wait_to_unlock: string;
	toast: ToastTranslations;
	confirm_claim: ConfirmClaimTranslations;
	wrong_network: string;
	wrong_network_description: string;
	switch_network: string;
}

export interface DepositWithdrawTranslations {
	deposit: {
		title: string;
		description: string;
		select_asset: string;
		amount: string;
		wallet: string;
		max: string;
		buy: string;
		button: string;
		connect_prompt: string;
		/** V2 vaults: optional claim in same tx via depositWithOpts */
		claim_wbtc_on_deposit: string;
	};
	withdraw: {
		title: string;
		description: string;
		sell: string;
		available_balances: string;
		total_balance: string;
		amount_to_withdraw: string;
		max: string;
		button: string;
		claim_all_button: string;
		select_asset: string;
		connect_prompt: string;
	};
	connect_wallet: string;
	transaction: TransactionTranslations;
}

export interface MetricsTranslations {
	balances: string;
	total: string;
	total_tooltip_title: string;
	total_tooltip_usdc: string;
	total_tooltip_disclaimer: string;
	total_help_link: string;
	current_earnings: {
		title: string;
		tooltip: string;
	};
	lifetime_earnings: {
		title: string;
		tooltip: string;
		periods: {
			"7d": string;
			"30d": string;
			"3m": string;
			lifetime: string;
		};
	};
}

export interface CurrentApyTranslations {
	title: string;
	tooltip: string;
	error: string;
}

export interface HowItWorksTranslations {
	title: string;
	step: string;
	steps: {
		share_link: { title: string; description: string };
		friend_deposits: { title: string; description: string };
		earn_yield: { title: string; description: string };
		duration: { title: string; description: string };
	};
}

export interface ReferralLinkTranslations {
	connect_prompt: string;
	connect_button: string;
	loading: string;
	your_magic_link: string;
	copy: string;
	copy_link: string;
	copied: string;
	share: string;
	share_title: string;
	share_text: string;
}

export interface ReferralStatsTranslations {
	total_referrals: string;
	active: string;
	total_earned: string;
	pending_rewards: string;
	next_week: string;
	reward_rate: string;
	reward_rate_description: string;
}

export interface ReferralHistoryTranslations {
	title: string;
	empty_state: string;
	loading_state: string;
	columns: {
		wallet: string;
		first_deposit: string;
		expiry: string;
		link_expiry: string;
		yield_rewards_until: string;
		their_yield: string;
		your_reward: string;
		status: string;
	};
	expiry_labels: {
		link_expiry: string;
		yield_rewards_until: string;
	};
	tooltips: {
		wallet: string;
		first_deposit: string;
		expiry: string;
		link_expiry: string;
		yield_rewards_until: string;
		their_yield: string;
		your_reward: string;
		status: string;
	};
	status: {
		active: string;
		pending: string;
		expired: string;
	};
}

export interface ReferralWithdrawTranslations {
	title: string;
	description: string;
	available: string;
	pending: string;
	distributed: string;
	amount: string;
	max: string;
	button: string;
	info: string;
	confirm_in_wallet: string;
	processing: string;
	claimed: string;
	try_again: string;
}

export interface ReferralTransactionsTranslations {
	title: string;
	loading: string;
	empty_state: string;
	load_more?: string;
	columns: {
		type: string;
		date: string;
		amount: string;
		transaction: string;
		status: string;
	};
	status: {
		completed: string;
		pending: string;
		failed: string;
	};
	types: {
		reward: string;
		withdraw: string;
	};
}

export interface TransactionHistoryTranslations {
	title: string;
	loading: string;
	empty_state: string;
	load_more?: string;
	fee?: string;
	pagination?: {
		previous: string;
		next: string;
	};
	columns: {
		type: string;
		date: string;
		amount: string;
		transaction: string;
	};
	types: {
		deposit: string;
		withdraw: string;
		yield_claimed: string;
	};
}

export interface DashboardPageTranslations {
	title: string;
	connect_banner: {
		title: string;
		description: string;
	};
}

export interface ShareToEarnPageTranslations {
	title: string;
	description: string;
	footer: {
		calculation: string;
		bonus: string;
	};
}

export interface RampPageTranslations {
	title: string;
	description: string;
	trade_type: string;
	asset: string;
	quotes: string;
	tab_buy: string;
	tab_sell: string;
	you_pay: string;
	you_receive: string;
	via: string;
	network: string;
	minimum: string;
	maximum: string;
	max: string;
	est_network_fee: string;
	loading_quotes: string;
	amount_outside_limits: string;
	no_quotes_available: string;
	checkout_failed: string;
	enter_amount: string;
	id_verified: string;
	select_provider: string;
	continue_with: string;
	failed_to_load_quotes: string;
	asset_modal: {
		title: string;
		description: string;
		close: string;
	};
	payment_modal: {
		title: string;
		description: string;
		close: string;
	};
	redirect_modal: {
		title: string;
		description: string;
		cancel: string;
	};
	deposit_modal: {
		title: string;
		description: string;
		amount: string;
		to: string;
		tag: string;
		confirm_in_wallet: string;
		confirming: string;
		send: string;
		switch_network: string;
		connect_prompt: string;
		transaction_failed: string;
		cancel: string;
	};
	quote: {
		moonpay_name: string;
		provider: string;
		assets: string;
		trade_types: string;
		continue_button: string;
	};
	toast: {
		transaction_submitted: string;
		transaction_processing: string;
		track_on_moonpay: string;
		transak_order_tracking: string;
		verification_failed: string;
	};
}

// Error translations from config/locales/en.yml errors: section
export interface ErrorTranslations {
	tokens_are_locked: string;
	amount_cannot_be_zero: string;
	insufficient_allowance: string;
	no_yield_to_claim: string;
	address_cannot_be_zero: string;
	transfer_locked: string;
	fee_too_high: string;
	harvest_conditions_not_met: string;
	harvest_cooldown_not_met: string;
	harvesting_not_allowed: string;
	vault_insufficient_balance: string;
	erc20_insufficient_balance: string;
	erc20_insufficient_allowance: string;
	erc20_invalid_approver: string;
	erc20_invalid_receiver: string;
	erc20_invalid_sender: string;
	erc20_invalid_spender: string;
	user_rejected: string;
	insufficient_gas: string;
	transaction_would_fail: string;
	network_error: string;
	wallet_disconnected: string;
	request_timeout: string;
	nonce_conflict: string;
	wrong_network: string;
	simulation_failed: string;
	unknown: string;
	transaction_failed: string;
}

export interface DashboardTranslations extends CommonTranslations {
	page: DashboardPageTranslations;
	components: {
		metrics: MetricsTranslations;
		current_apy: CurrentApyTranslations;
		deposit_withdraw: DepositWithdrawTranslations;
		transaction_history: TransactionHistoryTranslations;
	};
	errors: ErrorTranslations;
}

export interface VaultsHowItWorksTranslations {
	title: string;
	steps: {
		deposit: { title: string; description: string };
		earn_yield: { title: string; description: string };
		managed_allocation: { title: string; description: string };
		withdraw: { title: string; description: string };
	};
}

export interface VaultsPageTranslations {
	title: string;
	subtitle: string;
	active_position: string;
	apy: string;
	tvl: string;
	chain: string;
	previous_versions: string;
	previous_versions_plural: string;
	migrate: string;
	how_it_works: VaultsHowItWorksTranslations;
}

export interface VaultsTranslations extends CommonTranslations {
	page: VaultsPageTranslations;
}

export interface VaultDetailPageTranslations {
	current_apy: string;
	trailing_apy: string;
	your_position: string;
	deposited: string;
	claimable: string;
	claimable_tooltip: string;
	earned: string;
	earned_tooltip: string;
	claim: string;
	deposit: string;
	withdraw: string;
	connect_prompt: string;
	rewards: {
		title: string;
		subtitle: string;
		distribution_rate: string;
		distribution_rate_tooltip: string;
		per_day: string;
		last_harvest: string;
		next_harvest_est: string;
		next_harvest_est_tooltip: string;
		total_distributed: string;
		your_estimated_rewards: string;
		your_portion: string;
		daily_rate: string;
		footer: string;
	};
	transactions: {
		title: string;
		tabs: {
			all: string;
			deposits: string;
			withdrawals: string;
			claims: string;
		};
	};
	vault_info: {
		title: string;
		provider_allocation: string;
		max_drift: string;
		managed_by: string;
		provider: string;
		capital: string;
		current: string;
		target: string;
		drift: string;
		drift_tooltip: string;
		apy: string;
	};
	periods: {
		"7d": string;
		"30d": string;
		"90d": string;
	};
	earned_periods: {
		"7d": string;
		"30d": string;
		all: string;
	};
}

export interface VaultDetailTranslations extends CommonTranslations {
	page: VaultDetailPageTranslations;
	components: {
		deposit_withdraw: DepositWithdrawTranslations;
		transaction_history: TransactionHistoryTranslations;
	};
	errors: ErrorTranslations;
}

export interface PortfolioPageTranslations {
	title: string;
	subtitle: string;
	connect_banner: {
		title: string;
		description: string;
	};
	sections: {
		active_positions: string;
		recent_activity: string;
	};
	cards: {
		total_deposited: string;
		total_deposited_subtitle: string;
		claimable_rewards: string;
	};
	positions: {
		apy: string;
		claimable: string;
		deprecated: string;
		empty_state: string;
	};
}

export interface PortfolioTranslations extends CommonTranslations {
	page: PortfolioPageTranslations;
	components: {
		transaction_history: TransactionHistoryTranslations;
		lifetime_earnings: MetricsTranslations["lifetime_earnings"];
	};
}

export interface ShareToEarnTranslations extends CommonTranslations {
	page: ShareToEarnPageTranslations;
	components: {
		how_it_works: HowItWorksTranslations;
		referral_link: ReferralLinkTranslations;
		referral_stats: ReferralStatsTranslations;
		referral_history: ReferralHistoryTranslations;
		referral_withdraw: ReferralWithdrawTranslations;
		referral_transactions: ReferralTransactionsTranslations;
	};
}

export interface RampTranslations extends CommonTranslations {
	page: RampPageTranslations;
}
