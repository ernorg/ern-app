# Ern Marketing App

Marketing website for Ern.

## Quick Start

```bash
bun install
cp .env.example .env.local
bun run dev
```

Runs on `http://localhost:5004`.

## Environment Variables

Use `apps/marketing/.env.example` as the source of truth.

Required:

```bash
ALCHEMY_API_KEY=your_alchemy_api_key
CMS_API_URL=http://localhost:5003
NEXT_PUBLIC_SITE_URL=http://localhost:5004
```

Optional:

```bash
NEXT_PUBLIC_POSTHOG_KEY=
NEXT_PUBLIC_SENTRY_DSN=
SENTRY_AUTH_TOKEN=
```

Notes:
- There is no wallet connection in marketing.
- There is no basic auth layer in marketing proxy/middleware.

## Scripts

| Command | Description |
|---|---|
| `bun run dev` | Start dev server on port 5004 |
| `bun run build` | Production build |
| `bun run start` | Start production server |
| `bun run check` | Lint + format checks (Biome) |
| `bun run lint` | Lint only (Biome) |
| `bun run format` | Format files (Biome) |

## Stack

- Next.js 16 + React 19
- Tailwind CSS 4
- next-intl
- Payload CMS content API
- PostHog (optional)
- Sentry (optional)

## Routes

- `/`
- `/about-ern`
- `/share-and-earn`
- `/news`
- `/news/[slug]`
- `/privacy-policy`
- `/terms`
