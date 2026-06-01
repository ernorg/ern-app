## Skills

Use the shadcn/ui skill (installed at `.agents/skills/shadcn`) when working with shadcn components, registries, presets, or any file under `packages/ui/`. The skill provides component docs, CLI usage, and registry workflows — invoke it before guessing APIs.

## Rules

- **NEVER merge PRs.** Do not run `gh pr merge`, `--auto`, or any merge command. PRs must be reviewed by CI checks AND explicitly approved by the user before merging. No exceptions — even for "obvious" fixes.
- **Don't** create files I didn't ask for (README, tests, docs)
- **Don't** refactor or change code unrelated to the task
- **Don't** change existing imports/formatting unless asked
- **Don't** add custom Tailwind classes to design system components (Button, Heading, Eyebrow, Text, Tabs, Toggle, Badge, etc.) — use variant props only. The only acceptable className is for layout positioning (`mt-4`, `col-span-2`). Need new styling? Add a variant to the component file. Never override typography, spacing, or color with inline classNames on these components.
- **Don't** create custom interactive elements (buttons, toggles, tabs, inputs) when a component exists in `packages/ui/src/components/ui/`. Always use the DS component. Check the component list first.
- **Don't** use raw HTML (`<span>`, `<p>`, `<h2>`) for text that could use `Heading`, `Eyebrow`, or `Text` from the marketing design system.
- **Don't** use relative imports across package boundaries (no `../../packages/`). Import by package name.
- `ui` is the design source of truth. Apps should pass strings, numbers, URLs, booleans, and small enums whenever possible instead of recreating presentation in app code.
- Avoid `ReactNode` props for design-defining slots when a typed prop or shared `ui` composition can preserve parity.
- If Storybook and an app both need the same page or section, prefer one shared composition in `ui` instead of two separate assemblies.
- Use `cn()` only inside component definitions, never when consuming components.
- Check `packages/ui/src/components/` for available variants before using a component.
- All clickable frontend elements should have a pointer cursor
- See `packages/ui/CLAUDE.md` for the full design system reference and component lookup table.

## Illustration Style (Marketing)

Marketing pages use a **Bauhaus/risograph editorial** illustration style. When generating or commissioning illustrations for marketing sections, follow these rules:

- **Style**: Abstract geometric compositions with overlapping flat shapes at varied scales. Risograph-inspired overprint effects where shapes overlap. Subtle paper grain texture. NOT icons, NOT logos — rich editorial compositions with 15-25 visual elements each.
- **Palette (strict)**: Off-white `#F4F1EB`, charcoal `#1A1A1A`, warm stone gray `#B5B0A8`, light warm gray `#DDD8CF`, burnt orange `#E8612D`. No other colors.
- **Orange progression**: Orange is used sparingly in early steps and dominantly in the final/payoff step. This mirrors the UI component treatment where the last card gets primary color emphasis.
- **Composition**: Large background forms + smaller detailed elements. Some shapes cropped at frame edges. Mix of circles, arcs, rectangles, triangles. Thin connecting lines and dot grids for texture.
- **References**: Bloomberg Businessweek editorial art, Pentagram case studies, Swiss poster design. Think annual report illustrations, not app UI.
- **Format**: Square (1:1) aspect ratio, warm cream background matching `--surface-warm` so illustrations blend seamlessly into the section.
- **Usage**: Used in `HowItWorksSection` (with `image` prop on steps), and potentially other marketing sections that need visual storytelling.

## Response Style

Be direct. No fluff. Minimum tokens. No unnecessary explanations.

## Structure

| App | Stack | Command |
|-----|-------|---------|
| `apps/cms/` | Payload CMS, Next.js | `bun run dev:cms` |
| `apps/marketing/` | Next.js, Paraglide i18n | `bun run dev:marketing` |
| `apps/platform/` | Rails + Inertia | `bun run dev:platform` |
| `packages/ui/` | Component library + Storybook | `bun run dev:ui` |
| `packages/shared/` | Shared utilities | — |

Retired apps (do not edit) live in `apps/_archive/` — see `apps/_archive/README.md`.

```bash
bun run dev      # All active apps (except platform)
bun run build    # Build all
bun run check    # Lint + format
bun run test     # Run tests
```

## Imports

- Apps: `@/*` for local files
- `packages/ui/` internal: `@ui/*`
- `packages/shared/` internal: `@shared/*`
- Cross-package: import by name (`import { Button } from "ui"`)

## Environment Variables

Managed with [Doppler](https://doppler.com). Each app has a `doppler.yaml` pointing to its Doppler project. Dev scripts use `doppler run --preserve-env --` to inject secrets at runtime.

- Configure Doppler: `cd apps/<app> && doppler setup --no-interactive` (reads `doppler.yaml`)
- Set/update shared dev secrets: `doppler secrets set <KEY> <VALUE> -p <project> -c dev`
- Per-developer overrides (e.g. `DATABASE_URL`) go in `apps/<app>/.env.local` (gitignored, sourced before Doppler so local values win)
- **Never** commit plaintext secrets

## Conventions

Use `bun`. Conventional Commits with scopes: `cms`, `marketing`, `platform`, `ui`, `shared`, `deps`, `config`.

PR titles MUST follow Conventional Commits (e.g., `feat(platform): add sidebar`) — required for release-please.

## Worktrees

Use worktrees for feature branches to keep the main checkout clean:

```bash
# Create a worktree (copies env files, runs bun install)
bin/worktree my-feature          # based on main
bin/worktree my-feature develop  # based on another branch

# Auto-cd into the worktree
source bin/worktree my-feature

# Launch Claude, Codex, or Cursor in a bootstrapped repo worktree
bin/claude-worktree my-feature
bin/codex-worktree my-feature
bin/cursor-worktree my-feature

# Remove when done
bin/worktree-remove my-feature
bin/worktree-remove --force my-feature  # discard uncommitted changes
```

Worktrees live at `.worktrees/<branch>` inside the repo (gitignored). The script copies `apps/*/.env.local` files from the main worktree and configures Doppler for all apps with `doppler.yaml`.
Claude Code worktree sessions are also redirected into `.worktrees/` via the committed project hook. Codex should use `bin/codex-worktree`, and Cursor should use `bin/cursor-worktree`, so both get the same env copy and install flow.
Worktree cleanup expects the `trash` CLI to be available on the machine.

## Linear

Track features, bugs, refactors in Linear. Skip for typos/quick fixes.

1. Create issue (status: In Progress, assignee: me, project: Brain 1.0.0)
2. Branch using `gitBranchName` from issue response — **never custom names** (Linear auto-links only when branch matches)
3. Create PR → update issue to In Review → on merge update to Done

## Cursor Cloud specific instructions

The following applies **only** to Cursor Cloud agent VMs (Ubuntu, `ubuntu` user, PostgreSQL installed locally).

### First step: sync to latest main

Before doing any work, fetch and rebase onto the latest `origin/main` (unless the user explicitly specifies a different base branch):

```bash
git fetch origin
git rebase origin/main
```

If the rebase has conflicts, abort (`git rebase --abort`) and notify the user.

### Starting PostgreSQL

```bash
sudo service postgresql start
```

### JS/TS apps (cms, marketing)

The `DOPPLER_TOKEN` secret is injected as an env var. Configure Doppler for each app:

```bash
for app in apps/*/; do (cd "$app" && [ -f doppler.yaml ] && doppler setup --no-interactive); done
```

Create databases and override `DATABASE_URL` via `.env.local`:

```bash
sudo -u postgres createdb cms 2>/dev/null
echo 'DATABASE_URL="postgresql://ubuntu:ubuntu@127.0.0.1:5432/cms"' > apps/cms/.env.local
```

CMS migrations have a pre-existing issue on fresh databases (`20260224_fix_locale_enums.ts`). The CMS dev server may auto-create tables when started.

### Platform app (Rails + Inertia)

Ruby 3.4.5 is installed via mise. Doppler CLI is installed. The `DOPPLER_TOKEN` secret is injected as an env var.

```bash
export PATH="$HOME/.local/share/mise/installs/ruby/3.4.5/bin:$HOME/.local/bin:$HOME/.bun/bin:$PATH"
cd apps/platform
doppler setup --project platform --config dev --no-interactive
sudo -u postgres createdb ern_development_app 2>/dev/null
echo 'DATABASE_URL="postgresql://ubuntu:ubuntu@127.0.0.1:5432/ern_development_app"' > .env.local
DATABASE_URL="postgresql://ubuntu:ubuntu@127.0.0.1:5432/ern_development_app" doppler run --preserve-env -- bin/rails db:migrate
```

Start Rails + Vite manually (the `bin/dev` foreman wrapper fails under `dash`):

```bash
set -a && . ./.env.local && set +a
doppler run --preserve-env -- bin/rails s -p 3000 &
doppler run --preserve-env -- bin/vite dev &
```
