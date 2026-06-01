## Rules

- Always pass `req` in hooks for transaction safety
- Always set `overrideAccess: false` when querying with a user context
- Prevent hook loops with `context.skipHooks` flags
- Use `localized: true` on user-facing text fields
- Run `bunx payload migrate:create` after schema changes
- Run `bunx payload generate:importmap` after adding custom components

## Schema

**Collections:** Users, Media, Pages, BlogPosts, BlogCategories, LegalDocs
**Blocks:** Hero, Content, CTA (Pages.layout only)
**Roles:** admin (full access), editor (content only)
**Locales:** 12 languages, fallback enabled
**Storage:** Cloudflare R2 via @payloadcms/storage-s3

## Access Control

```typescript
// Public read with auth filter
const readAccess: Access = ({ req: { user } }) => {
  if (user) return true;
  return { status: { equals: "published" } };
};

// Editor/Admin write
const editorAccess: Access = ({ req: { user } }) => {
  if (!user) return false;
  return user.role === "admin" || user.role === "editor";
};
```

## Security Critical

```typescript
// WRONG — local API bypasses access control
await payload.find({ collection: 'posts', user })

// CORRECT
await payload.find({ collection: 'posts', user, overrideAccess: false })

// WRONG — breaks transaction atomicity
await req.payload.create({ collection: 'logs', data })

// CORRECT
await req.payload.create({ collection: 'logs', data, req })
```

## Migrations

Migrations run automatically on deploy. Generate with `cd apps/cms && bunx payload migrate:create`. If a migration fails, the deploy fails.

## Commands

```bash
bun run dev        # Start CMS on :5003
bunx tsc --noEmit  # Validate TypeScript
```

For Payload docs, use Context7 MCP or https://payloadcms.com/llms-full.txt
