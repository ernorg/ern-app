# Tools Platform Production Cutover Checklist

This is the exact step-by-step checklist to run the refactor in production and keep all services healthy.

## 1. Linear + Branch (required first)

1. Create/update a Linear issue (status: `In Progress`, project: `Brain 1.0.0`, assignee: you).
2. Create branch using Linear `gitBranchName` (no custom branch name).
3. Merge this PR before changing production envs/services.

## 2. Current Railway Mapping (important)

Service names in Railway are still legacy, but they now point to refactored app paths:

1. Railway service `brain-api` -> app path `apps/tools-api`
2. Railway service `brain-bot` -> app path `apps/ernesto-bot`
3. Railway service `cms` -> app path `apps/cms`

This is expected for now. Do not treat Railway auto-generated `RAILWAY_SERVICE_BRAIN_*` variables as legacy app envs.

## 3. Remove Legacy Env Keys

Delete these where present:

1. `BRAIN_API_WEBHOOK_URL`
2. `BRAIN_API_WEBHOOK_SECRET`
3. Any `BRAIN_API_*` key replaced by `TOOLS_API_*`

## 4. Required Production Env State

## 4.1 Railway `brain-api` (tools-api runtime)

Set from `apps/tools-api/.env.example`:

1. `NODE_ENV=production`
2. `ALLOWED_ORIGINS` must include production domains (`ern`, `cms`, `tools`)
3. `DATABASE_URL`
4. `BETTER_AUTH_SECRET`
5. `BETTER_AUTH_URL`
6. `GOOGLE_CLIENT_ID`
7. `GOOGLE_CLIENT_SECRET`
8. `TOOLS_API_WEBHOOK_SECRET`
9. `TOOLS_API_JOBS_SECRET`
10. `TRIGGER_SECRET_KEY`
11. `OPENROUTER_API_KEY`
12. `CMS_TRANSLATION_UPDATE_URL`
13. `CMS_WEBHOOK_SECRET`

## 4.2 Railway `cms`

Set from `apps/cms/.env.example`:

1. `DATABASE_URL`
2. `PAYLOAD_SECRET`
3. `TOOLS_API_WEBHOOK_URL`
4. `TOOLS_API_WEBHOOK_SECRET` (match `brain-api`)
5. `CMS_WEBHOOK_SECRET` (match `brain-api`)
6. `SITE_URL`
7. Optional S3/R2 keys

## 4.3 Vercel `tools-web`

Set from `apps/tools-web/.env.example`:

1. `VITE_API_BASE_URL` (point to tools-api public domain)
2. `VITE_APP_ENV`
3. Optional `VITE_SENTRY_DSN`

## 4.4 Railway `brain-bot` (ernesto-bot runtime)

Keep envs from `apps/ernesto-bot/.env.example`. Required minimum:

1. `TELEGRAM_BOT_TOKEN`
2. `OPENROUTER_API_KEY`
3. `OPENROUTER_MODEL`
4. `DATABASE_URL`
5. `ALLOWED_USER_IDS`

## 5. Railway Service Config (must match)

## 5.1 `brain-api`

1. Builder: Dockerfile
2. Dockerfile path: `apps/tools-api/Dockerfile`
3. Watch patterns: empty
4. Healthcheck path: `/health/ready`
5. Restart policy: `ON_FAILURE`, max retries `5`

## 5.2 `brain-bot`

1. Builder: Dockerfile
2. Dockerfile path: `apps/ernesto-bot/Dockerfile`
3. Watch patterns: empty
4. Restart policy: `ON_FAILURE`, max retries `10`

## 5.3 `cms`

1. Builder: Dockerfile
2. Dockerfile path: `apps/cms/Dockerfile`
3. Watch patterns: empty
4. Healthcheck path: `/admin`
5. Healthcheck timeout: `300`
6. Restart policy: `ON_FAILURE`, max retries `3`

## 6. Deploy Order

1. Deploy Railway `brain-api` (tools-api codepath).
2. Deploy Railway `brain-bot` (ernesto-bot codepath).
3. Deploy Railway `cms`.
4. Deploy Vercel `tools-web`.
5. Validate `marketing` still healthy.

## 7. Validation Checklist

1. `brain-api` responds on:
   - `GET /health/live`
   - `GET /health/ready`
2. `cms` healthcheck `/admin` is passing in Railway.
3. CMS webhook call to tools-api succeeds.
4. tools-web can call tools-api without CORS errors.
5. Trigger.dev deploy still works from `apps/tools-api`.
6. Local CI gates pass:
   - `bun run check`
   - `bun run test`

## 8. Rollback

1. Keep Railway/Vercel env snapshots before edits.
2. If failure occurs, restore previous env snapshot and redeploy prior image.
3. Re-apply cutover in this exact order: `brain-api` -> `brain-bot` -> `cms` -> `tools-web`.
