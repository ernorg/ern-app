# Monorepo-aware Dockerfile for Payload CMS
# Build context must be repository root

FROM oven/bun:1.3.10 AS base
ARG CACHEBUST=2

# Prune monorepo for this app
FROM base AS pruner
RUN bun install -g turbo@^2
WORKDIR /app
COPY . .
RUN turbo prune --scope=cms --docker

# Install Node.js only for build-time Payload CLI compatibility (bun/tsx conflict)
FROM base AS build-base
RUN apt-get update && apt-get install -y --no-install-recommends nodejs && rm -rf /var/lib/apt/lists/*

# Install dependencies from pruned lockfile
FROM build-base AS deps
WORKDIR /app
COPY --from=pruner /app/out/json/ .
# Note: --frozen-lockfile omitted because turbo prune generates a pruned lockfile
# that bun detects as "changed" vs the pruned package.json set
RUN bun install

# Build the application
FROM build-base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY --from=deps /app/apps/cms/node_modules ./apps/cms/node_modules
COPY --from=deps /app/packages/ui/node_modules ./packages/ui/node_modules
COPY --from=deps /app/packages/shared/node_modules ./packages/shared/node_modules
COPY --from=pruner /app/out/full/ .

# Copy root tsconfig (apps extend ../../tsconfig.json, not included by turbo prune)
COPY tsconfig.json ./tsconfig.json

ENV NEXT_TELEMETRY_DISABLED=1

WORKDIR /app/apps/cms
# Run payload importmap via node (not bun) to avoid tsx module resolution error
# Set S3_BUCKET=dummy so S3 client components are included in import map
RUN S3_BUCKET=dummy node ./node_modules/.bin/payload generate:importmap
ENV NODE_OPTIONS="--no-deprecation --max-old-space-size=8000"
# Next 16 made Turbopack default for `next build`, but next.config.mjs has a
# custom webpack config (extensionAlias for .js→.ts in workspace packages) that
# Turbopack ignores. Stay on webpack until that config is ported.
RUN bun run next build --webpack

# Production image
FROM base AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

RUN apt-get update && apt-get install -y --no-install-recommends nodejs ca-certificates && rm -rf /var/lib/apt/lists/*

RUN groupadd --system --gid 1001 nodejs && \
    useradd --system --uid 1001 --gid nodejs nextjs && \
    mkdir -p /home/nextjs && \
    chown nextjs:nodejs /home/nextjs

COPY --from=deps /app/node_modules ./node_modules
COPY --from=deps /app/apps/cms/node_modules ./apps/cms/node_modules
COPY --from=deps /app/packages/shared/node_modules ./packages/shared/node_modules
# Package sources (exports resolve to ./src/*.ts, needed by Payload CLI at runtime)
COPY --from=builder /app/packages/shared/src ./packages/shared/src
COPY --from=builder /app/packages/shared/package.json ./packages/shared/package.json
COPY --from=builder /app/packages/ui/src/lib/brand.ts ./packages/ui/src/lib/brand.ts
COPY --from=builder /app/packages/ui/package.json ./packages/ui/package.json
RUN if [ ! -e /app/node_modules/next ] && [ -e /app/apps/cms/node_modules/next ]; then ln -s ../apps/cms/node_modules/next /app/node_modules/next; fi

# Copy standalone output under app path
COPY --from=builder --chown=nextjs:nodejs /app/apps/cms/.next/standalone ./apps/cms/.next/standalone

# Copy public and static assets relative to where standalone server.js lives
# server.js is at apps/cms/.next/standalone/server.js and resolves __dirname
# so it looks for .next/static/ and public/ relative to that directory
COPY --from=builder /app/apps/cms/public ./apps/cms/.next/standalone/public
COPY --from=builder --chown=nextjs:nodejs /app/apps/cms/.next/static ./apps/cms/.next/standalone/.next/static

# Copy migration tooling (runs at container start)
COPY --from=builder /app/apps/cms/src/migrations ./apps/cms/src/migrations
COPY --from=builder /app/apps/cms/src/payload.config.ts ./apps/cms/src/payload.config.ts
COPY --from=builder /app/apps/cms/src/payload-types.ts ./apps/cms/src/payload-types.ts
COPY --from=builder /app/apps/cms/src/collections ./apps/cms/src/collections
COPY --from=builder /app/apps/cms/src/hooks ./apps/cms/src/hooks
COPY --from=builder /app/apps/cms/src/blocks ./apps/cms/src/blocks
COPY --from=builder /app/apps/cms/tsconfig.json ./apps/cms/tsconfig.json
# Copy root tsconfig.json (apps/cms/tsconfig.json extends ../../tsconfig.json)
COPY --from=builder /app/tsconfig.json ./tsconfig.json
COPY --from=builder /app/apps/cms/scripts/migrate-and-start.sh ./apps/cms/scripts/migrate-and-start.sh
RUN chmod +x ./apps/cms/scripts/migrate-and-start.sh

# Set correct permissions for prerender cache
RUN mkdir -p apps/cms/.next && chown nextjs:nodejs apps/cms/.next

USER nextjs

EXPOSE 3000
ENV PORT=3000
ENV HOSTNAME=0.0.0.0

# Start server
CMD ["./apps/cms/scripts/migrate-and-start.sh"]
