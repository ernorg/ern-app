# UI Package — Design System Rules

## The Golden Rule

**Use what exists. Never reinvent.**

Before writing ANY interactive element, check `packages/ui/src/components/ui/` for an existing component. If one exists, use it. If it doesn't have the variant you need, add a variant to the component — never work around it with custom markup or classNames.

## Source Of Truth

**The `ui` package is the source of truth for design. Apps should provide content, not recreate presentation.**

- Marketing and app packages should pass strings, numbers, URLs, booleans, and small enums whenever possible.
- Avoid `ReactNode` props for design-defining slots like headings, badges, eyebrow content, icons, screenshots, stat values, CTA groups, or section layouts.
- If a component needs multiple visual variants, encode them as explicit props or variant names in `ui` rather than letting apps pass custom JSX.
- Keep page and section compositions that define layout or visual relationships in `ui` when they are shared references for implementation and Storybook review.
- Use `ReactNode` only for narrow escape hatches where framework integration is required and design cannot drift, such as `linkComponent`, `logo`, or explicitly non-visual extension points.
- If Storybook and an app both need to render the same page or section, prefer one shared `ui` composition instead of two separate assemblies.

## Component Usage Rules

### NEVER add custom classNames to design system components

This is the most common mistake. Design system components (`Button`, `Heading`, `Eyebrow`, `Text`, `Tabs`, `Toggle`, `Badge`, etc.) must be used via their variant props only.

```tsx
// WRONG — overriding typography/color/spacing via className
<Heading className="text-primary text-3xl font-semibold">Title</Heading>
<Eyebrow className="text-primary">Label</Eyebrow>
<Button className="rounded-full px-6 bg-orange-600">Click</Button>
<Text className="text-sm text-foreground">Body</Text>

// RIGHT — use variant props
<Heading size="lg" tone="primary">Title</Heading>
<Eyebrow tone="primary">Label</Eyebrow>
<Button variant="solid" colorScheme="primary">Click</Button>
<Text size="sm">Body</Text>
```

If you need a style that no variant provides, **add a new variant or prop to the component file**, don't override with className. The only acceptable className on a DS component is for layout positioning (e.g., `className="mt-4"` or `className="col-span-2"`).

### NEVER override visual styles inline — edit the DS component instead

It is **forbidden** to override component design with inline classNames in app code. All visual styling — colors, backgrounds, hover states, active states, focus styles, typography — must be encoded as props or variants in the DS component itself. If a component lacks a state you need (e.g., `active`, `selected`, `highlighted`), add it to the component in `packages/ui/src/components/ui/`, not in the consuming app.

### NEVER create custom interactive elements when a DS component exists

Check this list before building custom markup:

| Need | Use this component | NOT this |
|------|-------------------|----------|
| Toggle between 2-3 options | `Tabs` or `ToggleGroup` | Custom `<button>` with pill styling |
| Tab content switching | `Tabs` + `TabsList` + `TabsTab` + `TabsPanel` | Custom state + conditional rendering |
| On/off toggle | `Toggle` | Custom `<button>` with pressed state |
| Grouped toggles | `ToggleGroup` | Multiple custom `<button>` elements |
| Slider input | `Slider` | Custom `<input type="range">` |
| Dropdown selection | `Select` or `DropdownMenu` | Custom `<select>` or popover |
| Text input | `Input` | Custom `<input>` |
| Scrollable area | `ScrollArea` | Custom `overflow-auto` div |

### NEVER use raw HTML for text when a typography component exists

```tsx
// WRONG
<span className="font-mono text-[10px] uppercase tracking-[0.12em] text-muted-foreground">Label</span>
<p className="text-muted-foreground text-base leading-relaxed">Body text</p>
<h2 className="font-display text-3xl font-medium tracking-tight">Title</h2>

// RIGHT
<Eyebrow>Label</Eyebrow>
<Text>Body text</Text>
<Heading size="lg">Title</Heading>
```

Exception: raw `<span>` for inline data values inside a component (e.g., formatted numbers, mono-spaced data readouts) where the text is not a label, heading, or body copy.

## Design System Components

### Typography (`components/marketing/`)
- **`Heading`** — display text. Props: `size` (sm/base/md/lg/xl/2xl/3xl), `weight` (light/regular/medium/semibold), `tone` (default/primary), `as`
- **`Eyebrow`** — mono uppercase labels. Props: `size` (sm/default), `tone` (default/primary), `as`
- **`Text`** — body copy. Props: `size` (sm/base/lg), `weight` (regular/medium), `as`

### Interactive (`components/ui/`)
- **`Button`** — all clickable actions. Props: `variant` (solid/soft/ghost/link), `colorScheme` (primary/secondary/destructive), `size` (sm/default/lg/xl). Size scale: sm=32px, default=40px, lg=44px, xl=52px (desktop heights). Icon sizes: `icon-sm`, `icon`, `icon-lg`, `icon-xl`
- **`Tabs`** — content switching. `TabsList` has `variant` (default/underline)
- **`ToggleGroup`** — segmented option selection. `variant` (default/outline), `size`
- **`Toggle`** — single on/off. `variant` (default/outline), `size`

### Menus (`components/ui/`)
- **`DropdownMenuItem`** — menu item. Props: `variant` (default/destructive), `inset`
- **`DropdownMenuRadioItem`** — selectable menu item within a `DropdownMenuRadioGroup`. Selected state: primary-tinted background (`bg-primary/10`), no check icon.

### Layout
- **`ScrollArea`** — custom scrollable containers. Props: `scrollFade`, `scrollbarGutter`

## Styling Conventions

- **Colors**: OKLCH format in CSS variables. Brand orange: `--primary`
- **Font stack**: Geist Variable (sans), Clash Grotesk (display/`font-display`), Geist Mono Variable (mono)
- **Border radius**: `rounded-[5px]` for buttons, `rounded-lg` for cards/inputs
- **Dark sections**: use `inverted` CSS class — swaps all CSS custom properties. Never manually set dark colors.
- **Shadows**: none — contrast-based UI
- **Borders**: Only for dividers and separators (`border-input`). NEVER use borders on inputs, cards, or container wrappers — use `bg-muted` fill instead.
- **Icons**: Phosphor Icons (`@phosphor-icons/react`) for UI, `@icons-pack/react-simple-icons` for brand logos
