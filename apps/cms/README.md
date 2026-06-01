# ERN CMS

Payload CMS for managing marketing website content. Deployed on Railway with Postgres and Cloudflare R2 storage.

## Development

```bash
# From monorepo root
bun run dev:cms    # Start CMS on http://localhost:5003

# From apps/cms
bun run dev
```

## Collections

| Collection | Purpose |
|------------|---------|
| Users | Admin/editor authentication |
| Media | Images and files (stored in R2) |
| Pages | Marketing pages with block-based layout |
| BlogPosts | Blog articles with rich text content |
| BlogCategories | Blog post categorization |
| LegalDocs | Terms, privacy policy, etc. |

## Blocks

Used in Pages layout field:

- **Hero** - Page header with image, CTA buttons
- **Content** - Rich text with width/alignment options
- **CTA** - Call-to-action section with buttons

## Schema Changes & Migrations

Migrations run automatically on deploy. When changing schema:

```bash
# 1. Make your changes to collections/fields/blocks
# 2. Generate migration
cd apps/cms && bunx payload migrate:create

# 3. Commit migration with your changes
git add src/migrations/
git commit -m "feat(cms): add new field"

# 4. Push/merge to main → deploys automatically
```

## Environment Variables

Required in Railway:

```
DATABASE_URL          # Postgres connection (Railway provides this)
PAYLOAD_SECRET        # Random string for auth tokens
SITE_URL              # Production URL (https://ern.app)

# R2 Storage
S3_BUCKET             # R2 bucket name
S3_ACCESS_KEY_ID      # R2 access key
S3_SECRET_ACCESS_KEY  # R2 secret key
S3_REGION             # "auto" for R2
S3_ENDPOINT           # https://<account-id>.r2.cloudflarestorage.com

# Optional
TOOLS_API_WEBHOOK_URL    # For auto-translation on publish
TOOLS_API_WEBHOOK_SECRET # Webhook auth token
```

## Deployment

Deployed on Railway. Pushes to `main` trigger automatic deploys.

Build process:
1. Install dependencies
2. Generate import map (includes S3 components)
3. Build Next.js
4. On container start: run migrations → start server

## Localization

12 locales with English as default and fallback enabled:
en, es, pt, fr, de, it, ja, ko, zh, ar, tr, vi
