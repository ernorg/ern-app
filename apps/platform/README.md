# App

A Rails 8.1 application with React frontend using Inertia.js and Vite.

## Tech Stack

- **Backend**: Ruby 3.4.5, Rails 8.1.2
- **Frontend**: React 19.2.0, TypeScript, Tailwind CSS
- **Database**: PostgreSQL
- **Asset Pipeline**: Vite Rails
- **Server**: Puma
- **Package Manager**: bun

## Prerequisites

Before you begin, ensure you have the following installed:

- Ruby 3.4.5 (use [mise](https://mise.jdx.dev/), [rbenv](https://github.com/rbenv/rbenv), or [rvm](https://rvm.io/))
- [Bun](https://bun.sh) (`curl -fsSL https://bun.sh/install | bash`)
- PostgreSQL
- [Doppler CLI](https://docs.doppler.com/docs/install-cli) (`brew install dopplerhq/cli/doppler`)
- Foreman (`gem install foreman`) — or [overmind](https://github.com/DarthSim/overmind)/[hivemind](https://github.com/DarthSim/hivemind)

## Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd app
   ```

2. **Install Ruby dependencies**
   ```bash
   bundle install
   ```

3. **Install JavaScript dependencies**
   ```bash
   bun install
   ```

4. **Set up environment variables**

   Development secrets are managed by [Doppler](https://doppler.com). Every process in `Procfile.dev` runs through `doppler run --preserve-env`, which injects secrets at runtime — there is no `.env` file to generate or maintain.

   ```bash
   doppler login
   doppler setup        # select project "platform", config "dev"
   ```

   **Override any value locally** by creating `.env.local` (git-ignored). `bin/dev` sources it before starting process managers, and npm scripts (`bun run rails`, `bun run console`) do the same. Because Doppler uses `--preserve-env`, variables already set in the environment (from `.env.local`) take precedence over Doppler values.

   ```bash
   echo 'DATABASE_URL=postgres:///ern_development?host=/tmp' >> .env.local
   ```

   See `.env.example` for the full list and descriptions of all available variables.

   > **Migrating from the old dotenvx setup?** If you have a stale `.env` file from a previous `bin/setup-env` run, `bin/dev` will automatically remove it on startup with a warning. Doppler is now the sole source of truth for platform secrets.

5. **Set up the database**
   ```bash
   bin/rails db:create
   bin/rails db:migrate
   bin/rails db:seed
   ```

## Running the Application

### Recommended: Using bin/dev

The recommended way to run the application is using `bin/dev`, which starts both the Rails server and Vite dev server:

```bash
bin/dev
```

This uses Foreman (or overmind/hivemind if available) to run processes from `Procfile.dev`, each wrapped in `doppler run --preserve-env`:
- **Rails server** (port 3000) - The main application server
- **Vite dev server** (port 3036) - Provides Hot Module Replacement (HMR) for instant frontend updates
- **Solid Queue** - Background job processing

Then visit `http://localhost:3000` in your browser.

### Alternative:

You can run just the Rails server:

```bash
bin/rails s
```

With `autoBuild: true` configured in `vite.json`, assets will be built on-demand, but you won't get Hot Module Replacement. For the best development experience with instant frontend updates, use `bin/dev`

## Development

### Where to Put a New Variable

Use this decision tree when introducing a new configuration value:

| Scenario | Where it goes |
|---|---|
| Runtime config that can change without a restart (e.g. fee %, feature flag) | `Config` model — editable from the admin panel |
| Non-secret that must exist at boot (e.g. a URL, a port, a feature name) | `.env.example` with a sensible default value |
| **Secret** needed in development (e.g. an API key, a private key) | Doppler `dev` config (via the dashboard or CLI) + `.env.example` (empty, for docs) |
| **Secret** needed at boot but **not required in development** (e.g. a production webhook key) | `.env.example` with an empty value and an `[OPTIONAL]` tag |

Production secrets are managed via Doppler's `prd` config and the hosting platform. They are never committed to the repository.

### Inspecting the Current Development Secrets

```bash
doppler secrets          # list all secrets in the current config
doppler secrets get MY_VAR   # get a single value
```

### Adding a New Environment Variable

**1. Document it in `.env.example`** (plain text, empty value):

```bash
# [OPTIONAL] What this does and where to get it
MY_NEW_VAR=
```

**2. Add the dev value to Doppler:**

```bash
doppler secrets set MY_NEW_VAR "the_actual_value"
```

Or use the [Doppler dashboard](https://dashboard.doppler.com). No file regeneration needed — the new value is picked up automatically on the next `bin/dev` or `bun run rails` invocation.

For **personal/optional values** that shouldn't be shared, add them to `.env.local` instead (git-ignored, takes precedence over Doppler).

**3. Use it in code:**

```ruby
# Ruby (server-side)
value = ENV.fetch("MY_NEW_VAR")
```

```typescript
// TypeScript (frontend — must be prefixed with VITE_)
const value = import.meta.env.VITE_MY_NEW_VAR
```

**4. Commit** the updated `.env.example`:

```bash
git add .env.example
git commit -m "add MY_NEW_VAR"
```

### Type Checking

Run TypeScript type checking:

```bash
bun run check
```

### Code Quality

The project uses RuboCop for Ruby code style:

```bash
bundle exec rubocop
```

### Security Audits

Run security audits:

```bash
# Ruby gems
bundle exec bundler-audit

# Rails security scanner
bundle exec brakeman
```

## Testing

Run the test suite:

```bash
bin/rails test
```

## Setup Contracts

Refer to the [README](../contracts/README.md) in the contracts folder.

## Features

For system tests (requires Chrome/Chromium):

```bash
bin/rails test:system
```

## Project Structure

- `app/` - Application code (controllers, models, views, React components)
- `config/` - Configuration files
- `db/` - Database migrations and seeds
- `public/` - Static assets
- `storage/` - SQLite database files
- `test/` - Test files

## Deployment

## Troubleshooting

### Port Already in Use

If port 3000 is already in use, you can specify a different port:

```bash
bin/rails server -p 3001
```

### Vite Assets Not Loading

- Check that you're accessing the app via `localhost` (not `127.0.0.1`)
- Clear browser cache and restart the Rails server
- Ensure JavaScript dependencies are installed: `bun install`

