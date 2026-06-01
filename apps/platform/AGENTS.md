This file captures project specific rules and common mistakes and confusion points agents may encounter while working in `apps/platform`. If you find something surprising or inconsistent, alert the developer you are working with and document it in this `AGENTS.md` file to help future agents avoid the same issue.

## Rules

- Use `apiFetch` from `@/lib/utils` for frontend API requests (handles CSRF + credentials); avoid raw `fetch` in app code.
- Use `@/` (or `~/`) aliases in frontend imports; avoid deep relative paths.
- Keep naming consistent: `kebab-case` for `.ts/.tsx` files, `snake_case` for `.rb` files.
- For Rails + Inertia pages, use `InertiaController` patterns (`render_with_translations`, `set_page_meta`).
- Follow the services pattern: put business logic in `app/services`, inherit from `ServiceBase`, and call via `.call` returning `success?`/`failed?` results.
- Contract addresses are database-managed at contract creation time via the admin deploy wizard.
- Contract addresses are immutable after creation and must never be editable in UI/API/admin update flows.
- Creating/deploying new contracts requires both `admin` and `deployer` roles.
- New contracts must be created inactive and require explicit manual activation.
- Support only V2 contract deployment/management flows.
- For web3 changes, update ABIs/config in `app/frontend/lib/wagmi/wagmi.config.ts` and run `bun run wagmi:gen`.
- For i18n, use Rails I18n + `Translatable`; do not implement ad-hoc locale handling.
- For env vars, document in `.env.example`; shared dev secrets go through Doppler (`doppler secrets set ...`); never commit plaintext secrets. Local overrides go in `.env.local` (git-ignored).
- In Ruby hashes, omit repeated values when possible (`foo:` instead of `foo: foo`).
- Admin access is gated by `has_any_role?` (any role), not `admin_role?`. Individual admin pages can further restrict via policy (e.g. `admin?` for admin-only pages, `access?` for all role-bearing users). See `AdminPolicy` for defaults and per-resource policies in `app/policies/admin/`.
- For one-off or operational tasks (backfills, syncs, data fixes), use the `maintenance_tasks` gem (`app/tasks/maintenance/`), **not** rake tasks. Subclass `MaintenanceTasks::Task`, use `no_collection` for non-iterating tasks. These are runnable from the admin UI at `/admin/maintenance_tasks`.
- Admin access is gated by has_any_role? (any role), not admin_role?. Users with at least one role have access to admin.
- Don't assume you know the API of dependencies. Check them first using Context7 MCP.

## Architecture

```text
app/
├── controllers/        # Rails controllers + Inertia entry points
│   ├── admin/          # Admin pages + JSON actions (inherit Admin::BaseController)
│   └── api/
│       ├── internal/   # Endpoints called by our own services (ernesto-bot, CI). Bearer secret auth, skip CSRF.
│       └── webhooks/   # Inbound event callbacks from external services (Alchemy, CMS). Skip CSRF.
├── frontend/           # React + TypeScript app code
│   ├── components/     # Feature components and `ui/` primitives
│   ├── pages/          # Inertia page components
│   ├── lib/            # Helpers (including CSRF-safe `apiFetch`)
│   └── wagmi.generated.ts
├── jobs/               # Async/background jobs
├── models/             # ActiveRecord models
├── services/           # Service objects (business logic via ServiceBase)
├── tasks/              # Maintenance tasks (maintenance_tasks gem)
└── views/              # Rails layouts/templates
```

## Contract events (local Anvil)

- **`Contract#address`** reads `VITE_ERN_<NAME>_ADDRESS` where `<NAME>` is `Contract#name` passed through `underscore.upcase` (e.g. `ernUSDCV2` → `VITE_ERN_USDCV2_ADDRESS`, not `VITE_ERN_USDC_V2_ADDRESS`).

## Provider APY (vault UI)

- `canonicalYieldProviderFromChainLabel` in `app/frontend/hooks/use-portfolio-positions.ts` must match `TrailingApy::ChainProviderCanonicalMap::CHAIN_TO_CANONICAL` in Ruby so on-chain `IProvider.name()` values map to the same canonical slugs as serialized `provider_allocations[].current_apy`.
