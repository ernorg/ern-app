# Dashboard Migration Summary

This document describes the migration of the Dashboard from `ern/frontend` to a standalone app in the `app/` directory.

## What Was Migrated

### Core Application
- ✅ Next.js 15.5.4 setup with App Router
- ✅ TypeScript configuration
- ✅ Tailwind CSS 4 with custom styling
- ✅ All dashboard components and dependencies

### Components
- ✅ All dashboard components (`components/dashboard/*`)
- ✅ Shared components (`components/shared/*`)
- ✅ UI components (`components/ui/*`)

### Infrastructure
- ✅ Wagmi + RainbowKit setup for wallet connections
- ✅ TanStack Query for state management
- ✅ All hooks (`hooks/*`)
- ✅ All helpers (`helpers/*`)
- ✅ All ABIs (`abis/*`)

### API Routes
- ✅ Price API routes (`/api/price/current`, `/api/price/historical`)
- ✅ Transaction history API (`/api/transactions`)

### Assets
- ✅ Fonts (Clash Grotesk)
- ✅ Icons
- ✅ Images

### Configuration
- ✅ Wagmi configuration with contract addresses
- ✅ Alchemy API integration
- ✅ Providers setup

## Changes Made

1. **Dashboard is now the home page**: 
   - Old: `/dashboard` route
   - New: `/` (root) route

2. **Simplified layout**:
   - Removed hero section, footer, and other landing page elements
   - Dashboard-focused layout with just MenuTop navigation

3. **MenuTop updated**:
   - Always shows wallet connection (since we're always on dashboard)
   - Removed "Launch App" button logic

4. **Port changed**:
   - New app runs on port 3001 (to avoid conflicts with original frontend on 3000)

## Running the App

```bash
cd app
bun install
bun dev
```

The app will run on http://localhost:3001

## Environment Variables Needed

> **Note:** This section describes the old Next.js app. For the current Rails app, see `.env.example`.

Create `app/.env.local` (legacy Next.js):
```bash
NEXT_PUBLIC_WALLET_CONNECT_PROJECT_ID=your_reown_project_id  # Get from https://dashboard.reown.com
ALCHEMY_API_KEY=your_alchemy_api_key
NEXT_PUBLIC_VERCEL_ENV=development
```

## Project Structure

```
app/
├── app/
│   ├── api/              # API routes
│   ├── layout.tsx        # Root layout
│   └── page.tsx          # Home page (dashboard)
├── components/
│   ├── dashboard/        # Dashboard components
│   ├── shared/           # Shared components
│   └── ui/               # UI components
├── lib/
│   ├── wagmi/            # Wagmi configuration
│   └── alchemy/          # Alchemy API integration
├── hooks/                # Custom React hooks
├── helpers/              # Helper functions
├── abis/                 # Contract ABIs
└── providers/            # React providers
```

## Next Steps

1. Test all functionality:
   - Wallet connection
   - Deposits
   - Withdrawals
   - Balance display
   - Transaction history
   - Price charts

2. Customize as needed:
   - Update branding/styling
   - Add features
   - Remove unused components

3. Deploy when ready


