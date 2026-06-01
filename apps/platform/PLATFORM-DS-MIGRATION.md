# Platform Design System Migration

**Branch:** `feat/platform-v2-design`
**Date started:** 2026-04-11
**Status:** Migration complete. All components migrated. Visual polish ongoing.

---

## What was decided

These decisions were made through a structured grill-me session before any code was written.

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Brand color | Adopt DS orange `oklch(0.6562 0.1795 39.848)` | One brand, one orange. The platform's "Bitcoin orange" was a placeholder. |
| Borders | Transparent (`--border: transparent`) | DS philosophy: separation via spacing + background contrast, not lines. |
| Fonts | Geist Variable (body) + Clash Grotesk (display) + Geist Mono (data) | Full brand alignment with marketing. Replaced Inter. |
| Display font | Use Clash Grotesk for page headings | Same heading system as marketing. Full brand consistency. |
| Border radius | Adopt DS 6px base (was 10px) | Sharper containers, architectural grid identity (Attio-inspired). |
| Dark mode | localStorage + React context, system preference default | FOWT prevention via inline `<script>` in ERB layout. Three-state cycle: light / dark / system. |
| Navbar pattern | Centered text links with active dot indicator (matching marketing) | Simpler, consistent with marketing. Active state via orange dot. |
| Header separation | Transparent → `bg-background/80 backdrop-blur-lg` on scroll | Auto-hide on scroll down, reveal on scroll up. |
| Mobile nav | Bottom sheet drawer (vaul) with two-panel navigation | Consistent with marketing. Main panel + language panel. |
| Icons | Phosphor Icons (was Lucide) | DS standard. Migrated all 51 files. |
| Logo | Shared `Logo` component from `packages/ui` | Single source of truth. Replaced static SVG `<img>`. |
| Components | Target: replace local UI components with DS imports | **Deferred to Phase 2.** Radix -> Base UI migration is non-trivial. |
| Navbar location | Lives in `apps/platform` | Web3 deps (wagmi, wallet) shouldn't leak into `packages/ui`. |

---

## What was done (Phase 1)

**84 files changed, ~1200 insertions, ~800 deletions**

### Design system configuration (monorepo root)
- Created `.impeccable.md` -- brand context for AI design agents (audience, personality, references)
- Created `DESIGN.md` -- 9-section visual spec following Stitch/awesome-design-md format
- Updated `CLAUDE.md` -- added Design Context summary for all agents
- Downloaded reference DESIGN.md files to `docs/design-references/` (Vercel, Stripe, Linear, IBM)

### Foundation (tokens, fonts, dependency)
- Added `"ui": "workspace:*"` to platform's `package.json`
- Replaced hardcoded `application.css` tokens with `@import "ui/styles.css"`
- Kept platform-specific animations (shake, pulse, flash) and admin tooltip CSS
- Removed Google Fonts CDN (Inter, Geist Mono CDN) from ERB layout
- Added Clash Grotesk FontShare CDN link
- Added `@fontsource-variable/geist` and `@fontsource-variable/geist-mono` as dependencies
- Updated Vite config: `@ui` resolve alias + `fs.allow` for monorepo root
- Changed Inertia progress bar color to brand orange `#E8612D`

### Dark mode
- Created `theme-provider.tsx` -- React context with localStorage + system preference
- Created `theme-toggle.tsx` -- three-state cycle (light/dark/system) with Desktop/Moon/Sun icons
- Added FOWT prevention inline `<script>` in `application.html.erb`
- Wired `ThemeProvider` into `providers.tsx`
- Placed `ThemeToggle` in the app header

### Icon migration (Lucide -> Phosphor)
- Migrated all 51 files from `lucide-react` to `@phosphor-icons/react`
- Added `IconContext.Provider` with `{ className: "ph-icon", weight: "regular" }`
- Removed `lucide-react` from `package.json`
- Key mappings: ExternalLink->ArrowSquareOut, ChevronRight->CaretRight, Loader2->SpinnerGap, AlertCircle->WarningCircle, Search->MagnifyingGlass, Settings->GearSix, Home->House, etc.

### Navbar redesign
- Rewrote `app-header.tsx` with DS visual language
- Desktop: sticky `bg-card` header, centered text nav links, Logo from `packages/ui`
- Mobile: hamburger drawer (vaul) sliding from right
- Added `aria-current="page"` on active nav links
- Lowered AuditBadge/Docs visibility breakpoints (`xl` -> `lg`/`md`)
- Replaced hardcoded colors with semantic tokens (`bg-success`, `bg-foreground/*`)

### Visual polish (token migration)
- Replaced `bg-emerald-*`, `bg-green-*`, `bg-red-*`, `bg-amber-*` with semantic `bg-success`, `bg-destructive`, `bg-warning` across ~20 files
- Removed `border border-border` from cards, sections, dialogs across portfolio, vaults, vault-detail, swaps, share-to-earn, deposit/withdraw, referral components
- Replaced `bg-black/*` overlays with `bg-foreground/*` for dark mode compatibility
- Removed `shadow-sm` from all Card usages (DS is shadow-averse)
- Removed layout gradients (`bg-gradient-to-b from-background to-muted/20` -> `bg-background`)
- Added `font-display tracking-tight` to page headings (portfolio, vaults, share-to-earn)
- Updated toast configs to use semantic tokens

### Codex review findings (all addressed)
- Dark mode: normalized stale "system" localStorage key, tracked system preference in React state, 3-state toggle cycle
- Navbar: aria-current, breakpoint gap fix, removed inline className overrides on Button
- Icons: clean pass (zero issues)

---

## What was done (Phase 2 P0)

**3 components migrated, ~98 consumer files updated, 3 local files deleted**

### Button migration (39 consumers)
- Changed import from `@/components/ui/button` to `"ui"` across all files
- Variant mapping: `default` → `solid`+`colorScheme="primary"`, `outline` → `soft`, `destructive` → `solid`+`colorScheme="destructive"`, `ghost`/`link` unchanged
- Size mapping: platform `default`(h-9) → DS `sm`(h-9), platform `lg`(h-10) → DS `default`(h-11)
- `asChild` → `render` prop conversion in `admin-sidebar.tsx` (6 instances)
- `fullWidth` → `className="w-full"` (layout-only, allowed per DS rules)
- Buttons now pill-shaped (`rounded-full`) per DS standard
- Deleted `app/frontend/components/ui/button.tsx`

### Card migration (40 consumers)
- Changed import from `@/components/ui/card` to `"ui"` across all files
- Sub-components map 1:1: Card, CardHeader, CardTitle, CardDescription, CardContent, CardFooter
- `spacing="flush"` → `className="py-0"` (4 usages in bridge/ramp)
- `spacing="compact"` → `className="space-y-5 p-4 sm:p-6"` (2 usages in bridge/ramp)
- Cards now `rounded-2xl` per DS standard
- Deleted `app/frontend/components/ui/card.tsx`

### Input migration (19 consumers)
- Changed import from `@/components/ui/input` to `"ui"` across all files
- Added `variant` prop to DS Input (`packages/ui`): `"default"`, `"amount"`, `"ghost"`
- `amount` variant: large 3.75rem numeric input for deposit/withdraw flows
- `ghost` variant: borderless inline input (renamed from platform's "transparent")
- `variant="transparent"` → `variant="ghost"` in `bridge.tsx`
- Deleted `app/frontend/components/ui/input.tsx`

### Visual verification
- Tested portfolio, vaults, vault detail, share & earn, admin login in browser
- Verified both light and dark mode
- Buttons: pill shape, correct color schemes, proper sizing
- Cards: rounded-2xl, no borders, proper spacing
- Inputs: default bordered inputs, amount inputs in deposit flows
- Vite build passes, TypeScript clean (zero errors)

---

## What was done (Phase 3 — Navbar Redesign)

### Layout changes
- Moved header outside `<main>` for full-width sticky positioning
- Added transparent→blur background (`bg-background/80 backdrop-blur-lg`) with auto-hide on scroll (400px delta down to hide, 16px up to show)

### Desktop navigation
- Centered navigation with `absolute left-1/2`, `gap-x-8`, `lg:` breakpoint
- Active dot indicator (orange, matching marketing navbar)
- Moved "Docs" from right-side button into nav items as external link with ArrowUpRight icon
- Simplified right side: ThemeToggle (matching marketing 2-state) + LocaleSelector (Globe dropdown) + ConnectButton
- Removed AuditBadge from navbar (kept in footer)

### Mobile navigation
- Replaced right-side drawer with bottom sheet (vaul, matching marketing)
- Added two-panel mobile drawer (main + language panel)

### New/changed files
- `app-header.tsx` — full rewrite with centered nav, scroll behavior, bottom sheet mobile drawer
- `theme-toggle.tsx` — simplified to 2-state toggle (matching marketing)
- `layouts/app-layout.tsx` — header moved outside `<main>`
- New `locale-selector.tsx` — DropdownMenuRadioGroup from shared UI package

---

## What was NOT done (remaining backlog)

### Local UI components
All components have been migrated to the shared DS (`packages/ui`). The only remaining local component is:

| Component | Local file | Notes |
|-----------|-----------|-------|
| `AnimatedNumber` | `ui/animated-number.tsx` | Custom animation, intentionally kept local |

### Admin pages token cleanup
Admin pages still have hardcoded palette colors (`bg-green-*`, `bg-red-*`, `bg-emerald-*`). Lower priority since admin is internal-only. Files:
- `pages/admin/testnet.tsx`
- `pages/admin/referral-rewards.tsx`
- `pages/admin/config.tsx`
- `pages/admin/audit.tsx`
- `pages/admin/contract-new.tsx`
- `pages/admin/reward-contract/allocations.tsx`
- `pages/admin/reward-contract/allocation-detail.tsx`

### Chart colors centralization
`pages/admin/stats.tsx` has 15+ hardcoded hex colors for Recharts series (`#22c55e`, `#ef4444`, `#6366f1`). Consider defining a `CHART_COLORS` constant using DS chart tokens.

### Bridge/ramp page borders
`pages/bridge.tsx` (~14 hits) and `pages/ramp.tsx` (~20 hits) still have `border border-border` in many places. Partially addressed but needs a thorough pass.

### Icon sizing consistency
Mixed `size-4` vs `h-4 w-4` patterns across migrated files. Cosmetic only but worth standardizing to `size-4`.

### `@tailwindcss/forms` dependency
Still in `package.json`. Verify it's no longer needed (DS handles its own input styling) and remove if safe.

### Impeccable design review
Run a full `/impeccable:audit` and `/impeccable:critique` on the shipped version with connected wallet state to evaluate:
- Data-dense layouts (portfolio with positions, vault detail with charts)
- Deposit/withdraw flow UX
- Empty states vs loaded states
- Responsive behavior at all breakpoints

---

## Design system files created

| File | Purpose |
|------|---------|
| `.impeccable.md` | Brand context for AI design agents (audience, personality, visual references) |
| `DESIGN.md` | 9-section visual specification (colors, typography, components, layout, depth) |
| `CLAUDE.md` (updated) | Design Context summary section for all agents |
| `docs/design-references/vercel-DESIGN.md` | Reference: Vercel's design system |
| `docs/design-references/stripe-DESIGN.md` | Reference: Stripe's design system |
| `docs/design-references/linear-DESIGN.md` | Reference: Linear's design system |
| `docs/design-references/ibm-DESIGN.md` | Reference: IBM Carbon design system |

---

## How to continue

1. **Visual debt cleanup:** Remove remaining `border border-border` in bridge/ramp pages, clean up admin hardcoded palette colors
2. **Remaining shadows:** Strip `shadow-sm`/`shadow-md` from any lingering local primitives
3. **Icon sizing:** Standardize mixed `size-4` vs `h-4 w-4` patterns to `size-4`
4. **`@tailwindcss/forms`:** Verify it's no longer needed and remove if safe
5. **Design audit:** Run `/impeccable:audit` and `/impeccable:critique` on the full app with connected wallet state
