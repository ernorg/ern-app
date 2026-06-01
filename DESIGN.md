# Ern Design System

## 1. Visual Theme & Atmosphere

Ern is a financial product designed by an editorial studio — calm, precise, trustworthy, like a Swiss private bank rendered as a web interface. The page is predominantly light: a barely-warm off-white canvas (`oklch(0.97 0 0)`) with near-black text (`oklch(0.141 0.005 285.823)`), creating a clean, institutional environment where data and typography do the heavy lifting. There are no photos, no 3D elements, no decorative illustrations — geometry and type only.

The design is built on a deliberate contrast between sharp and soft. Containers, cards, and section backgrounds use geometric edges (0px radius on marketing, `rounded-2xl` on app cards). Buttons break this grid with full pill shapes (`rounded-full`), creating a tactile, human interruption in an otherwise architectural layout. This sharp-container-plus-soft-button principle — inspired by Attio — gives every interactive element an unmistakable clickability.

Depth comes from background-color layering, never shadows. Cards sit on `bg-card` (pure white) against `bg-background` (off-white). Alternating `.warm` sections introduce a barely-perceptible warm tint (`oklch(0.97 0.007 70)`) for rhythm. The `.inverted` class flips to a dark surface for CTA bands and footers. Borders are set to `transparent` by default — separation is spatial, not linear.

The signature brand orange (`oklch(0.6562 0.1795 39.848)`) is used surgically: one primary CTA per viewport, key data highlights, and the "Open App" button. Never splashed broadly. The restraint is what makes it pop.

**Key Characteristics:**
- Clash Grotesk for display headings — tight tracking, `leading-none`, weight 400 (regular) default
- Geist Variable for body/UI — clean geometric sans, standard tracking
- Geist Mono for labels/data — uppercase, `tracking-[0.12em]`, section identifiers
- Background-color layering for depth: `bg-background` → `bg-card` → `bg-muted`, never shadows
- `--border: transparent` — no visible borders between elements by default
- Brand orange used surgically — only on primary CTAs and 1–2 data accent points per section
- Full dark/light theme support via `.dark` class, with `.inverted` for contrast sections within a page
- `.warm` class for barely-there warm surface tinting in alternating sections
- All interactive transitions at 80ms ease — fast, precise, not bouncy

## 2. Color Palette & Roles

All colors use OKLCH format for perceptual uniformity. Neutrals carry a subtle blue-purple undertone (hue ~286) that creates subconscious cohesion with the overall cool-professional feel, while the brand accent cuts through with a warm orange (hue ~40).

### Primary
- **Brand Orange** (`oklch(0.6562 0.1795 39.848)` / `#E8612D`): `--primary`. Primary CTAs, key data highlights, brand moments. The only warm chromatic color in the UI chrome.
- **Primary Foreground** (`oklch(0.98 0.016 73.684)`): Text on orange backgrounds — a warm near-white.

### Surfaces
- **Background** (`oklch(0.97 0 0)`): `--background`. Page canvas — barely off-white, not sterile pure white.
- **Card** (`oklch(1 0 0)`): `--card`. Pure white card surfaces, creating subtle lift against the background.
- **Muted** (`oklch(0.93 0.002 286.35)`): `--muted`. Secondary surfaces, alternating rows, recessed areas.
- **Warm Background** (`oklch(0.97 0.007 70)`): `.warm --background`. Hero sections, feature bands with barely-perceptible warm cream tint.
- **Warm Muted** (`oklch(0.945 0.01 70)`): `.warm --muted`. Warm recessed surfaces.

### Text
- **Foreground** (`oklch(0.141 0.005 285.823)`): `--foreground`. Primary text, headings. Near-black with a blue-cool micro-tint — never pure `#000`.
- **Secondary Foreground** (`oklch(0.21 0.006 285.885)`): `--secondary-foreground`. Strong secondary text.
- **Muted Foreground** (`oklch(0.552 0.016 285.938)`): `--muted-foreground`. Descriptions, captions, secondary body text.

### Interactive
- **Input** (`oklch(0.92 0.004 286.32)`): `--input`. Form field backgrounds and borders.
- **Ring** (`oklch(0.705 0.015 286.067)`): `--ring`. Focus ring color for keyboard navigation.
- **Selection**: `oklch(0.6562 0.1795 39.848 / 15%)` — brand-orange tinted text selection.

### Accent Colors (Data & Status)
- **Emerald** (`oklch(0.58 0.14 160)` / foreground `oklch(0.98 0.01 160)`): Success states, positive yield indicators.
- **Blue** (`oklch(0.54 0.10 260)` / foreground `oklch(0.98 0.01 260)`): Informational states.
- **Graphite** (`oklch(0.37 0.01 270)` / foreground `oklch(0.98 0 0)`): Neutral/muted accent.
- **Violet** (`oklch(0.55 0.12 300)` / foreground `oklch(0.98 0.01 300)`): Supplementary data.
- **Amber** (`oklch(0.58 0.13 85)` / foreground `oklch(0.98 0.01 85)`): Warning states.
- **Rose** (`oklch(0.56 0.14 10)` / foreground `oklch(0.98 0.01 10)`): Error/destructive accents.

### Semantic Status
- **Destructive** (`oklch(0.577 0.245 27.325)`): Error states, dangerous actions.
- **Success**: `--color-emerald-500` / foreground `--color-emerald-700`.
- **Warning**: `--color-amber-500` / foreground `--color-amber-700`.
- **Info**: `--color-blue-500` / foreground `--color-blue-700`.

### Chart Palette
Five-step monochromatic orange ramp for data visualization, from light amber to deep burnt orange:
- `--chart-1`: `oklch(0.837 0.128 66.29)` — lightest
- `--chart-2`: `oklch(0.705 0.213 47.604)`
- `--chart-3`: `oklch(0.6562 0.1795 39.848)` — brand primary
- `--chart-4`: `oklch(0.553 0.195 38.402)`
- `--chart-5`: `oklch(0.47 0.157 37.304)` — deepest

### Dark Theme
Dark mode swaps all surface tokens via `.dark` class:
- Background: `oklch(0.09 0 0)` — deep near-black
- Card: `oklch(0.16 0 0)` — elevated dark surface
- Primary: `oklch(0.7509 0.1377 46.496)` — orange shifts lighter for contrast
- Muted foreground: `oklch(0.55 0 0)` — pure achromatic gray
- Input: `oklch(1 0 0 / 15%)` — semi-transparent white fill

## 3. Typography Rules

### Font Families
- **Display**: `"Clash Grotesk"`, fallback: `ui-sans-serif, system-ui, sans-serif`. Used exclusively for headings on marketing pages and display-scale text.
- **Body/UI**: `"Geist Variable"`, fallback: `ui-sans-serif, system-ui, sans-serif`. All body text, UI labels, buttons, navigation.
- **Mono**: `"Geist Mono Variable"`, fallback: `ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace`. Data labels, section identifiers, monospace numbers.

### Heading Hierarchy (Clash Grotesk)

| Role | Size (mobile) | Size (desktop) | Weight | Line Height | Letter Spacing | Notes |
|------|---------------|----------------|--------|-------------|----------------|-------|
| Display 3XL | 48px | 80px | 400 (Regular) | 1.02 | -0.04em / -3px | Maximum impact, homepage hero |
| Display 2XL | 32px | 64px (lh: 68px) | 400 | 1.06 | -0.03em / -2px | Secondary hero |
| Display XL | 34px | 52px | 400 | 1.06 | -0.03em / -2px | Section heroes |
| Display LG | 30px | 44px | 400 | none | -0.03em | Section headings (default) |
| Display MD | 22px | 24px | 400 | — | -0.01em | Card headings, sub-sections |
| Display Base | 20px | 20px | 400 | — | tight | Smaller headings |
| Display SM | 18px | 18px | 400 | snug | tight | Compact headings |

**Weight variants:** `light` (300), `regular` (400, default), `medium` (500), `semibold` (600).
**Tone variants:** `default` (foreground), `primary` (brand orange).

### Body Hierarchy (Geist Variable)

| Role | Size | Weight | Line Height | Notes |
|------|------|--------|-------------|-------|
| Body LG | 16px → 18px → 20px (responsive) | 400 | relaxed | Introduction text, feature descriptions |
| Body Base | 16px | 400 | relaxed | Standard reading text |
| Body SM | 14px | 400 | relaxed | Secondary body, captions |
| Body Medium | 16px | 500 | relaxed | Emphasized body text |

### Eyebrow Labels (Geist Mono)

| Role | Size | Weight | Letter Spacing | Transform | Notes |
|------|------|--------|----------------|-----------|-------|
| Eyebrow Default | 11px | 500 | 0.12em | uppercase | Section identifiers, category labels |
| Eyebrow SM | 10px | 500 | 0.12em | uppercase | Compact labels |

**Tone variants:** `default` (muted), `primary` (orange), plus all accent colors (emerald, blue, graphite, violet, amber, rose).

### Principles
- **Clash Grotesk for personality, Geist for function**: Display type creates brand identity; body type stays invisible and legible. Never use Clash Grotesk for body text or Geist for display headings.
- **Regular weight display**: Unlike Stripe (300) or Vercel (600), Ern uses weight 400 for display headings. The authority comes from the font's character, not weight extremes.
- **Progressive tracking compression**: Letter-spacing tightens with size — `-0.04em` at 80px, `-0.03em` at 52px, `-0.01em` at 24px, `tight` at 18px.
- **Monospace as structural device**: Geist Mono uppercase labels with generous `0.12em` tracking serve as architectural section markers. They are the "structural labels" of the design — small, precise, and always uppercase.
- **No bold body text**: Maximum body weight is `medium` (500). Emphasis comes from weight shifts within a narrow range (400→500), not from bold (700).
- **Responsive heading sizes**: Every heading size above MD uses `clamp()`-style responsive scaling via Tailwind's responsive prefixes (`md:text-[52px]`).

## 4. Component Stylings

### Buttons

All buttons use `rounded-full` (pill shape) and include `pointer-coarse` enlarged touch targets.

**Solid Primary (Orange)**
- Background: `bg-primary` (brand orange)
- Text: `text-primary-foreground` (warm near-white)
- Border: `border-primary`
- Hover/Pressed: `bg-primary/90`
- Use: Main CTA ("Open App", "Deposit"), one per viewport max

**Solid Secondary (Neutral)**
- Background: `bg-foreground` (near-black in light, near-white in dark)
- Text: `text-background`
- Border: `border-foreground/10`
- Hover/Pressed: `bg-foreground/90`
- Use: Default actions, secondary CTAs

**Soft**
- Background: `bg-foreground/10` (translucent foreground wash)
- Text: `text-foreground` or `text-primary` (per colorScheme)
- Border: transparent
- Hover/Pressed: `bg-foreground/15`
- Use: Secondary actions, toolbar buttons

**Ghost**
- Background: transparent
- Text: `text-foreground` or `text-primary`
- Border: transparent
- Hover/Pressed: `bg-accent` or `bg-primary/10`
- Use: Toolbar actions, icon buttons, low-emphasis triggers

**Link**
- Background: none, height: auto, padding: 0, no radius
- Text: `text-foreground` or `text-primary`
- Hover/Pressed: `text-foreground/70` or `text-primary/80`
- Use: Inline text links

**Sizes:**

| Size | Height (mobile) | Height (desktop) | Padding | Font Size |
|------|----------------|-----------------|---------|-----------|
| SM | 36px | 32px | 12px h | 12px (xs) |
| Default | 44px | 40px | 18px h | 14px (sm) |
| LG | 48px | 44px | 24px h | 15px |
| XL | 64px | 56px | 36px h | 16px (base) |
| Icon SM | 32px sq | 28px sq | — | — |
| Icon | 40px sq | 36px sq | — | — |
| Icon LG | 48px sq | 44px sq | — | — |

**Disabled state:** `opacity-50 cursor-not-allowed pointer-events-none`.

### Cards & Containers
- Background: `bg-card` (pure white) — lifts against `bg-background` (off-white)
- Border: none (inherited `transparent` from `--border`)
- Radius: `rounded-2xl` (16px) on app cards
- Shadow: none — depth is purely from background contrast
- Content padding: `p-6` (24px)
- CardFrame uses `bg-muted/72` overlay for grouped/stacked cards

**Marketing cards (design language):**
- Radius: 0px — sharp containers for structural grid identity
- Separation via hairline dividers and spacing, not borders or shadows

### Badges
- Shape: pill (`rounded-full`)
- Single size: `h-6.5` mobile / `h-5.5` desktop, `text-base` / `text-sm`
- Weight: `font-medium`
- Default variant: `bg-primary text-primary-foreground` (orange pill)
- Secondary: `bg-secondary text-secondary-foreground`
- Outline: `border-input bg-background text-foreground`
- Status variants: `bg-{status}/8 text-{status}-foreground` (translucent wash + dark text)

### Inputs & Forms
- Wrapper: `rounded-lg border border-input bg-background`
- Text: `text-base` mobile / `text-sm` desktop
- Placeholder: `text-muted-foreground/72`
- Focus: `border-ring ring-[3px] ring-ring/24`
- Error: `border-destructive/36`, focus: `border-destructive/64 ring-destructive/16`
- Disabled: `opacity-64`
- Dark mode: `bg-input/32`
- Height: SM 30px/26px, Default 34px/30px, LG 38px/34px (mobile/desktop)

### Navigation
- Clean horizontal nav on page background, no background or border
- Geist Variable for text links, near-black color
- "Open App" CTA in brand orange, `rounded-full`
- Sticky on scroll with subtle background fade-in
- Mobile: hamburger collapse

## 5. Layout Principles

### Spacing System
Tailwind 4 default spacing scale based on 4px base unit:
- Micro: 1px, 2px, 4px (fine adjustments, borders)
- Small: 6px, 8px, 12px (component internal spacing)
- Medium: 16px, 20px, 24px (element gaps, padding)
- Large: 32px, 40px, 48px (section internal spacing)
- XL: 64px, 80px, 96px, 160px (section separation)

### Grid & Container
- Max content width: **1440px** (`.container` utility)
- Padding: `20px` mobile, `80px` desktop (`padding-inline`)
- Card grid: `grid-template-columns: repeat(auto-fill, minmax(320px, 1fr))` via `--grid-card`
- Cards must be direct grid children (no wrapper divs) for equal-height rows

### Whitespace Philosophy
- **Generous whitespace as design element**: Empty space communicates the same quiet confidence as the typography. Sections breathe with 80px+ vertical gaps.
- **Asymmetric compositions**: Hero content left, data right — not centered-everything. Asymmetry feels designed; centering feels default.
- **Background-color zoning**: Alternating `bg-background` → `.warm` → `.inverted` sections create visual rhythm without borders or dividers.
- **Dense data, generous chrome** (Stripe principle): Financial data displays are tightly packed, but the UI frame around them is spacious. Controlled density in a beautiful frame.

### Border Radius Scale
- **0px**: Marketing containers, section backgrounds, marketing cards — the structural grid identity
- **`--radius-sm`** (2px): Micro elements
- **`--radius-md`** (4px): Small containers
- **`--radius-lg`** (6px): Base radius
- **`--radius-xl`** (10px): Comfortable elements
- **`--radius-2xl`** (14px): Standard cards
- **`--radius-3xl`** (18px): Large panels
- **`rounded-full`** (9999px): Buttons, badges, icon buttons, tags — the deliberate soft contrast against angular containers

## 6. Depth & Elevation

| Level | Treatment | Use |
|-------|-----------|-----|
| Flat (Level 0) | No shadow, `bg-background` | Page canvas, default surface |
| Surface (Level 1) | No shadow, `bg-card` (pure white) | Cards on off-white background — depth through background contrast only |
| Recessed (Level 1b) | No shadow, `bg-muted` | Alternating rows, secondary surfaces, input fills |
| Warm (Level 1c) | No shadow, `.warm` class | Hero sections, feature bands with warm cream tint |
| Inverted (Level 2) | No shadow, `.inverted` class | Dark CTA bands, footer — complete theme flip |
| Shadow-SM | `0 0 #0000` (effectively zero) | Available but disabled — intentionally no shadow |
| Shadow-MD | `0 28px 90px -72px rgb(0 0 0 / 0.16)` | Reserved for rare floating elements only (popovers, dropdowns) |
| Focus | `ring-2 ring-ring ring-offset-1 ring-offset-background` | Keyboard focus on all interactive elements |

**Depth Philosophy**: Ern follows IBM's shadow-averse approach. Depth is achieved entirely through background-color layering — stacking surfaces of different lightness values rather than adding box-shadows. The `--shadow-sm` token is explicitly set to `0 0 #0000` (zero), and `--shadow-md` uses extreme negative spread (`-72px`) to keep elevation barely perceptible. In dark mode, both shadows are zeroed entirely. This flatness is intentional: when everything is flat, the rare shadow (a popover, a dropdown) carries genuine meaning.

## 7. Do's and Don'ts

### Do
- Use Clash Grotesk for display headings and Geist Variable for everything else — never mix their roles
- Use OKLCH for all color definitions — perceptually uniform, future-proof
- Use `bg-muted` fills and background-contrast for depth — not shadows or visible borders
- Use brand orange (`--primary`) surgically — one CTA per viewport, key data accents only
- Use `rounded-full` on buttons and badges — the deliberate soft contrast against sharp containers
- Use Geist Mono uppercase with `tracking-[0.12em]` for section labels and data identifiers
- Use the `.warm` class for alternating section rhythm on marketing pages
- Use `tabular-nums` (Geist Mono) for financial data display — APY, balances, yields
- Use the accent color palette (emerald, blue, violet, etc.) for data visualization, not decoration
- Apply transitions at 80ms ease — fast and precise, matching the calm personality
- Use transparent borders (`--border: transparent`) — separation through spacing and background contrast

### Don't
- Don't use shadows on cards, containers, or sections — `--shadow-sm` is zeroed intentionally
- Don't use visible borders (`border-t`, `border-b`, `border-input`) for section or item separation — use spacing and background contrast
- Don't use brand orange decoratively — it's reserved for interactive moments and key data
- Don't use bold (700) weight on any text — maximum is semibold (600), and only in specific heading and button contexts
- Don't center everything — asymmetric layouts feel designed, centered layouts feel default
- Don't use photos, 3D elements, or decorative illustrations — typography and geometry only
- Don't use crypto jargon ("protocol", "DeFi", "TVL", "liquidity") — speak to normal people
- Don't use warm accent colors in the neutral UI chrome — the palette is cool blue-purple neutrals with one warm orange accent
- Don't use gradient text or gradient backgrounds — surfaces are flat, solid OKLCH colors
- Don't use bounce or elastic easing — real objects decelerate smoothly
- Don't use border-left/border-right accent stripes on cards — this is the most overused AI design pattern
- Don't add `rounded-full` to containers/cards — pill shape is exclusively for buttons, badges, and tags

## 8. Responsive Behavior

### Breakpoints
| Name | Width | Key Changes |
|------|-------|-------------|
| Mobile | <640px | Single column, increased touch targets, larger text, `px-5` container padding |
| Tablet | 640–768px | 2-column grids begin, heading sizes scale up |
| Desktop | 768–1024px | Full navigation visible, `px-20` container padding |
| Large Desktop | 1024–1440px | Full layout, maximum content density |
| Max | >1440px | Centered with margins, max-width 1440px |

### Touch Targets
- Buttons include `pointer-coarse:after:absolute pointer-coarse:after:min-h-11 pointer-coarse:after:min-w-11` — invisible 44px minimum touch targets on coarse pointer devices
- Badge links get the same pointer-coarse treatment
- Mobile component sizes are 1 step larger than desktop (e.g., Button default: h-11 mobile, h-10 desktop)
- Scroll padding: 80px desktop, 64px mobile (for sticky header)

### Collapsing Strategy
- Hero headings: 80px → 48px → 32px as viewport narrows
- Typography uses responsive sizing: `text-[34px] md:text-[52px]`
- Navigation: horizontal links + CTA → hamburger menu
- Card grids: `repeat(auto-fill, minmax(320px, 1fr))` handles breakpoints automatically
- Container padding: `20px` → `80px` (`px-5` → `px-20` at 768px)
- Badge text: `text-base` (16px) on mobile, `text-sm` (14px) on desktop
- Button heights: 44px → 40px (default), 48px → 44px (lg) on mobile → desktop

## 9. Agent Prompt Guide

### Quick Color Reference
- Primary CTA: Brand Orange `oklch(0.6562 0.1795 39.848)`
- CTA Foreground: `oklch(0.98 0.016 73.684)`
- Background: `oklch(0.97 0 0)` (barely off-white)
- Card Surface: `oklch(1 0 0)` (pure white)
- Heading text: `oklch(0.141 0.005 285.823)` (near-black, blue-cool tint)
- Body text: `oklch(0.552 0.016 285.938)` (muted foreground)
- Muted surface: `oklch(0.93 0.002 286.35)`
- Warm background: `oklch(0.97 0.007 70)`
- Border: `transparent` (no visible borders)
- Focus ring: `oklch(0.705 0.015 286.067)` with ring-offset
- Destructive: `oklch(0.577 0.245 27.325)`
- Selection: `oklch(0.6562 0.1795 39.848 / 15%)` (orange wash)

### Example Component Prompts
- "Create a hero section on warm background (`.warm` class). Headline at 80px Clash Grotesk weight 400, `leading-[1.02]`, `tracking-[-3px]`, `text-foreground`. Subtitle at 20px Geist weight 400, `leading-relaxed`, `text-muted-foreground`. Solid primary button (`bg-primary text-primary-foreground`, `rounded-full`, `h-11 px-5`). Secondary button (`bg-foreground text-background`, `rounded-full`, `h-11 px-5`)."
- "Design a card: `bg-card rounded-2xl p-6`, no border, no shadow. Title at `font-semibold text-lg`. Description at `text-muted-foreground text-sm`. Content in `CardPanel` with `p-6`."
- "Build a status badge: `bg-success/8 text-success-foreground rounded-full h-5.5 px-1.5 text-sm font-medium`. No border."
- "Create an eyebrow label: Geist Mono, `text-[11px] font-medium uppercase tracking-[0.12em] text-muted-foreground`."
- "Design an input: `rounded-lg border border-input bg-background`. Focus: `border-ring ring-[3px] ring-ring/24`. Placeholder: `text-muted-foreground/72`. Height: `h-7.5` desktop."
- "Build a section with rhythm: first section normal `bg-background`, second section `.warm` class for cream tint, third section `.inverted` class for dark CTA band."

### Iteration Guide
1. Background-color layering is the depth system — `bg-background` → `bg-card` → `bg-muted` → `.warm` → `.inverted`. Never use shadows for depth.
2. Brand orange appears on: primary CTA button (one per viewport), key data highlights (APY, yield), the "Open App" nav button. Nowhere else.
3. Heading typography: Clash Grotesk weight 400 with progressive tracking compression. Body: Geist weight 400–500.
4. Buttons are always `rounded-full`. Containers are never `rounded-full`.
5. Use `tabular-nums` on financial data (yields, balances, APY) for columnar alignment.
6. Eyebrow labels are the structural spine: Geist Mono, uppercase, 0.12em tracking, muted-foreground. They identify sections without competing with headings.
7. Transitions are 80ms ease — not 150ms, not 300ms. Fast precision, not leisurely motion.
8. Status colors use translucent washes: `bg-{color}/8 text-{color}-foreground`. Never solid-colored status badges.

---

## Scope Note

This DESIGN.md reflects the shared design system in `packages/ui/` and its current implementation in `apps/marketing`. The platform app (`apps/platform`) currently uses a legacy design and will be migrated to this system. When working on the platform, use this spec as the target, not the current platform code.
