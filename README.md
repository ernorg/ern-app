# Ern Monorepo

[Ern](https://ern.app) is a non-custodial DeFi protocol on Ethereum. Users deposit stablecoins (USDC, USDT); capital earns yield through lending markets such as Aave, and that yield is converted to Bitcoin (wBTC) for depositors on a regular schedule. Principal stays in self-custody and can be withdrawn without lockups.

This repository holds Ern’s product code: the dapp and admin (`apps/platform`), marketing site, CMS, shared UI library, and supporting packages under `packages/`.


## Tech Stack

- **Runtimes:** Bun + Ruby 3.4
- **Frontend:** React 19, Inertia.js, Vite 7, Next.js 16
- **Backend:** Rails 8 (platform)
- **CMS:** Payload CMS
- **Database:** PostgreSQL
- **Styling:** Tailwind CSS v4
- **UI:** `packages/ui` component library (shadcn patterns)
- **Code Quality:** Biome, TypeScript (strict), RuboCop
- **Deployment:** Railway + Vercel + Render

## Structure

```
apps/
  platform/     # Dapp + Admin (Rails + React/Inertia)
  cms/          # Payload CMS (port 5003)
  marketing/    # Marketing site - Next.js 16 (port 5004)
  _archive/     # Retired apps kept for historical reference (see apps/_archive/README.md)
packages/
  ui/           # Component library + Storybook (port 5005)
  shared/       # Shared utilities
  tools/
    types/      # Shared DTO and API types
    sdk/        # Typed API client
    config/     # Shared env/config parsing
```

## Apps

| App | Purpose | Run command |
|-----|---------|-------------|
| `apps/platform` | Dapp + Admin (Rails + React/Inertia) | `cd apps/platform && bin/dev` |
| `apps/cms` | CMS (Payload + Next.js) | `bun run dev:cms` |
| `apps/marketing` | Marketing website | `bun run dev:marketing` |

Retired apps live in [`apps/_archive/`](apps/_archive/README.md) and are excluded from CI, releases, and scanners.

## Getting Started

```bash
# 1. Install dependencies
bun install

# 2. Set up Doppler (one-time)
brew install dopplerhq/cli/doppler
doppler login
for app in apps/*/; do (cd "$app" && [ -f doppler.yaml ] && doppler setup --no-interactive); done

# 3. Run
bun run dev       # Run all active apps (except platform)
bun run dev:ui    # Run Storybook
bun run dev:cms   # Run CMS
```

## Environment Variables

We use [Doppler](https://doppler.com) to manage secrets. Each app has a Doppler project, and `doppler run --preserve-env --` injects secrets at runtime during local development.

**How it works:**
- Each app has a `doppler.yaml` pointing to its Doppler project + config
- Dev scripts use `doppler run --preserve-env --` to inject secrets at runtime
- Per-developer overrides go in `apps/<app>/.env.local` (gitignored, sourced before Doppler so local values win)
- `.env.example` files document available variables and defaults
- Secrets are managed in the [Doppler dashboard](https://dashboard.doppler.com) or via `doppler secrets set`

**First-time setup:**

```bash
# 1. Install Doppler CLI
brew install dopplerhq/cli/doppler

# 2. Log in
doppler login

# 3. Configure each app (run from each app directory, reads doppler.yaml)
for app in apps/*/; do (cd "$app" && [ -f doppler.yaml ] && doppler setup --no-interactive); done
```

**Adding a new environment variable:**

```bash
# 1. Add the variable to the app's .env.example with a description and default
echo 'MY_NEW_VAR=default-value' >> apps/cms/.env.example

# 2. Set the real dev value in Doppler
doppler secrets set MY_NEW_VAR "the-real-dev-value" -p cms -c dev

# 3. Commit the .env.example update
git add apps/cms/.env.example
git commit -m "feat(cms): add MY_NEW_VAR"
```

**Updating an existing shared secret:**

```bash
doppler secrets set DATABASE_URL "postgres://user:pass@host:5432/db" -p cms -c dev
```

**Local overrides (e.g. DATABASE_URL):**

```bash
# Create a .env.local in the app directory (gitignored, sourced before Doppler so local values win)
echo 'DATABASE_URL="postgresql://me@localhost:5432/cms"' > apps/cms/.env.local
```

**CI/Production:** Environment variables are synced from Doppler to the hosting platform (Vercel, Railway) via Doppler integrations.

## Scripts

| Command | Description |
|---------|-------------|
| `bun run dev` | Start all active apps (except platform) |
| `bun run dev:platform` | Platform only |
| `bun run dev:ui` | Storybook |
| `bun run dev:cms` | CMS only |
| `bun run dev:marketing` | Marketing site only |
| `bun run build` | Build all packages |
| `bun run check` | Lint + format check |

## Worktrees

Use worktrees to work on multiple branches simultaneously without stashing or switching:

```bash
# Create a worktree for a new branch (based on main by default)
bin/worktree my-feature

# Create a worktree based on a different branch
bin/worktree my-feature develop

# Auto-cd by sourcing the script
source bin/worktree my-feature

# Launch Claude, Codex, or Cursor in the same bootstrapped repo worktree
bin/claude-worktree my-feature
bin/codex-worktree my-feature
bin/cursor-worktree my-feature

# Remove a worktree when done
bin/worktree-remove my-feature
```

The create script:
- Creates the worktree at `.worktrees/<branch>` inside the repo
- Copies `apps/*/.env.local` from the main worktree
- Runs `bun install`
- Redirects Claude Code worktree sessions into the same `.worktrees/` flow
- Lets Cursor users open the same bootstrapped `.worktrees/` checkout with `bin/cursor-worktree`
- Uses the `trash` CLI for cleanup when removing worktrees

## CMS Schema Changes

Migrations run automatically on deploy. When changing CMS schema:

```bash
# 1. Make changes to collections/fields/blocks in apps/cms/src/
# 2. Generate migration
cd apps/cms && bunx payload migrate:create

# 3. Commit migration with your changes
git add apps/cms/src/migrations/
git commit -m "feat(cms): describe your change"

# 4. Push to main → Railway deploys → migrations run automatically
```

## Deployment

| App | Platform | Trigger |
|-----|----------|---------|
| cms | Railway | Push to main |
| marketing | Vercel | Push to main |
| platform | Render | Push to main + manual trigger |

## Commits

Use [Conventional Commits](https://www.conventionalcommits.org/) with scopes:

```
feat(platform): add new feature
fix(cms): resolve bug
docs(marketing): update readme
chore(deps): update dependencies
```

Valid scopes: `platform`, `cms`, `marketing`, `ui`, `shared`, `deps`, `config`

## Adding a New Next.js App

When adding a new Next.js app that uses the shared UI package:

1. Add `"ui": "workspace:*"` to dependencies
2. Add `transpilePackages: ["ui"]` to `next.config.ts`
3. Configure webpack/turbopack to resolve UI's `@/*` alias (see `apps/marketing/next.config.ts`)
4. Import styles: `@import "ui/styles.css";` in your globals.css
5. Use `"use client"` directive when using UI components with React context
