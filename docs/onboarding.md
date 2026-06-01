# Developer Onboarding

## Prerequisites

- [Bun](https://bun.sh) (latest)
- [PostgreSQL 17](https://www.postgresql.org/) (Homebrew: `brew install postgresql@17`)
- [Doppler CLI](https://docs.doppler.com/docs/install-cli) (`brew install dopplerhq/cli/doppler`)

## Setup

```bash
# 1. Clone the repo
git clone git@github.com:ernorg/monorepo.git && cd monorepo

# 2. Install dependencies
bun install

# 3. Log in to Doppler and configure each app
doppler login
for app in apps/*/; do (cd "$app" && [ -f doppler.yaml ] && doppler setup --no-interactive); done

# 4. Create local databases
createdb tools_api
createdb cms
createdb brain_bot_dev

# 5. Create .env.local files for your local DATABASE_URLs
# .env.local takes precedence over Doppler (sourced into shell before doppler run, gitignored)
echo 'DATABASE_URL="postgresql://<your-user>@localhost:5432/tools_api"' > apps/tools-api/.env.local
echo 'DATABASE_URL="postgresql://<your-user>@localhost:5432/cms"' > apps/cms/.env.local
echo 'DATABASE_URL="postgresql://<your-user>@localhost:5432/brain_bot_dev"' > apps/ernesto-bot/.env.local

# 6. Run CMS migrations
bun run dev:cms  # Payload runs migrations on startup — wait for it to finish, then ctrl+c

# 7. Start everything
bun run dev
```

## Environment Variables

Secrets are managed with [Doppler](https://doppler.com). Dev scripts use `doppler run --preserve-env --` to inject secrets at runtime.

```bash
# Configure Doppler for all apps (one-time, reads doppler.yaml in each app)
for app in apps/*/; do (cd "$app" && [ -f doppler.yaml ] && doppler setup --no-interactive); done

# Configure a single app
cd apps/cms && doppler setup --no-interactive

# Add/update a shared dev secret
doppler secrets set <KEY> "<value>" -p <project> -c dev
```

### Local overrides with .env.local

For values that differ per developer (e.g. `DATABASE_URL`), create a `.env.local` file in the app directory. Dev scripts source `.env.local` into the shell before running Doppler, so local values take precedence.

```bash
# Example: override DATABASE_URL for local dev
echo 'DATABASE_URL="postgresql://me@localhost:5432/tools_api"' > apps/tools-api/.env.local
```

## Ports

| App | Port |
|-----|------|
| tools-web | 5000 |
| tools-api | 5001 |
| ernesto-bot | 5002 |
| cms | 5003 |
| marketing | 5004 |
| storybook | 5005 |

## Common Tasks

| Task | Command |
|------|---------|
| Run all apps | `bun run dev` |
| Run single app | `bun run dev:tools-web`, `dev:tools-api`, `dev:cms`, `dev:marketing`, `dev:ernesto` |
| Storybook | `bun run dev:ui` |
| Lint + format | `bun run check` |
| Build all | `bun run build` |
| CMS migration | `cd apps/cms && bunx payload migrate:create` |
