# Changelog

## [1.22.0](https://github.com/ernorg/monorepo/compare/v1.21.0...v1.22.0) (2026-02-27)


### Features

* **ernesto-bot:** add Langfuse observability and /admin status command ([decb0a1](https://github.com/ernorg/monorepo/commit/decb0a17f84db891d004cc794201c76edad02824))
* **ernesto-bot:** add Langfuse observability and /admin status command ([7505512](https://github.com/ernorg/monorepo/commit/750551249690a2382f186c0b9b14c1f17aa21546))
* **ernesto-bot:** observability, prompt caching, and admin command ([3b130d3](https://github.com/ernorg/monorepo/commit/3b130d3155ce12d3cf165eb337d7538e3886161a))
* **platform:** add EIP-165 support to Provider and enforce in Vault constructor ([e31324b](https://github.com/ernorg/monorepo/commit/e31324b0901c1626cd3c1cd3ecbb1f1f0c4d4d6f))
* **platform:** add ERC4626 decimals offset and provider sanity check ([a49e694](https://github.com/ernorg/monorepo/commit/a49e69474758a431155a3fb3bce8d00421367457))
* **platform:** add harvest infrastructure to Provider base ([911734a](https://github.com/ernorg/monorepo/commit/911734a27689902fb002c7c179c5fd1ae39a4cb6))
* **platform:** add HodlProvider for idle fund reserves ([c017653](https://github.com/ernorg/monorepo/commit/c01765371db61f623e24ab1dc97aa8ee19e866ce))
* **platform:** add HodlProvider for idle fund reserves ([c345208](https://github.com/ernorg/monorepo/commit/c34520813ed3be28d969dd94394a856ea0463f8d))
* **platform:** add rescue functions for mistakenly sent tokens ([0f638cc](https://github.com/ernorg/monorepo/commit/0f638cc897b32bece13160ffe5c81d8b33036bf7))
* **platform:** add SparkProvider contract ([0aa7353](https://github.com/ernorg/monorepo/commit/0aa73537deb016f715620a8eee7a3c28226eaa38))
* **platform:** enhance admin layout and user stats ([95bc100](https://github.com/ernorg/monorepo/commit/95bc100d86adfc5cc7514290d19e915069267bcd))
* **platform:** enhance admin layout and user stats ([309a902](https://github.com/ernorg/monorepo/commit/309a902871c37ed665126ac450ee948d8af77d72))
* **platform:** implement AaveProvider for Aave V3 ([d16178e](https://github.com/ernorg/monorepo/commit/d16178e00e18ccacfe823d633c7e858a180ada8b))
* **platform:** implement ErnVaultV2 contract ([a820503](https://github.com/ernorg/monorepo/commit/a820503bece51e3f7bc151a63525e489d8961be9))
* **platform:** implement locale switcher in app footer ([f3564aa](https://github.com/ernorg/monorepo/commit/f3564aae55246bffda80167a782ad64dfa94ead2))
* **platform:** implement locale switcher in app footer and update locale handling in app header ([c8934aa](https://github.com/ernorg/monorepo/commit/c8934aaca39524c0fd43951793d156618edd8d1b))
* **platform:** implement multi-provider rebalance to target ratios ([371b423](https://github.com/ernorg/monorepo/commit/371b42309fa715753f6d77ae0e23874482d97944))
* **platform:** Platform translations ([ad2b370](https://github.com/ernorg/monorepo/commit/ad2b370be231e8b0e28f9f8c05ffc61d6e312826))
* **platform:** rebase onto main, add harvester and harvest tests ([8ebc0c0](https://github.com/ernorg/monorepo/commit/8ebc0c0c053c973e97b99772a802a5b5b5031019))


### Bug Fixes

* **ernesto-bot:** add missing types to AgentResponse interfaces ([e13e5f6](https://github.com/ernorg/monorepo/commit/e13e5f69f349a18a48c957e6e29f738bbe19b252))
* **ernesto-bot:** add missing types to AgentResponse interfaces ([02c47b8](https://github.com/ernorg/monorepo/commit/02c47b8ca1df2cabe8b6f646749dd413361bf57b))
* **ernesto-bot:** increase maxSteps to 15 and improve response logging ([4a08a73](https://github.com/ernorg/monorepo/commit/4a08a73af5d6b3f747685550dd966331578196ee))
* **ernesto-bot:** increase maxSteps to 15 and improve response logging ([aa0f992](https://github.com/ernorg/monorepo/commit/aa0f9920c4b80f49541c874fa5709d6e2d76128f))
* **ernesto-bot:** prevent markdown parsing inside inline code ([bebf060](https://github.com/ernorg/monorepo/commit/bebf060157593c977a38daae16721f99c6891cb4))
* **ernesto-bot:** register agent with Mastra instance for Langfuse tracing ([8eeff01](https://github.com/ernorg/monorepo/commit/8eeff011e7fac1ba51c647b24889ae48fceba5d3))
* **ernesto-bot:** restrict /admin command to ADMIN_USER_ID only ([f16b5a9](https://github.com/ernorg/monorepo/commit/f16b5a96ecbd5bc1e14bf4ec9abfb92ece683845))
* **ernesto-bot:** restrict /admin to DMs and require both Langfuse keys ([805a29b](https://github.com/ernorg/monorepo/commit/805a29b0aebf41d76367d1c13d1d8bad95959ef2))
* **ernesto-bot:** restrict /admin to DMs and require both Langfuse keys ([f26cb88](https://github.com/ernorg/monorepo/commit/f26cb886446f8e97e5c8838e137e908866887dfb))
* **ernesto-bot:** support multiple admin IDs via ADMIN_USER_IDS env var ([0c66fef](https://github.com/ernorg/monorepo/commit/0c66fefe2552538977cb62cd7cb7cc85ab203b9a))
* harden security headers per pentest findings ([bf6c7a6](https://github.com/ernorg/monorepo/commit/bf6c7a694751da243f169b07f55d4021031095b8))
* **marketing:** add security headers to vercel config ([8c35ac7](https://github.com/ernorg/monorepo/commit/8c35ac7308b73a637a60dd3422d39067c95cb37c))
* **platform:** add nonce attribute to Vite tags for enhanced security ([653273b](https://github.com/ernorg/monorepo/commit/653273b0f76b820b2606b5f08e9a5ac20cc13780))
* **platform:** add nonce attribute to Vite tags for enhanced security ([7e01e85](https://github.com/ernorg/monorepo/commit/7e01e853e62eaa7d43622eb0d3c6649b58cefb0c))
* **platform:** add reserve existence checks to MockAavePool ([3709068](https://github.com/ernorg/monorepo/commit/37090684e47f3cad6d73f7f652e4f501ce9abe90))
* **platform:** address review feedback for SparkProvider ([deb10c7](https://github.com/ernorg/monorepo/commit/deb10c748caee2991d890151bfd79004a7ac51eb))
* **platform:** address review feedback on AaveProvider ([f52159e](https://github.com/ernorg/monorepo/commit/f52159ed22988d439f9d29867bd29f8fe5b23683))
* **platform:** address review feedback on ErnVaultV2 ([510a6ef](https://github.com/ernorg/monorepo/commit/510a6ef3b33c33d326e7a16c35e4bda152f218c1))
* **platform:** assert withdraw return value to satisfy slither unused-return ([201afb9](https://github.com/ernorg/monorepo/commit/201afb944b473e87c59a01e47591203b0d00eec8))
* **platform:** clarify comment for past-end-of-stream skip ([558dad0](https://github.com/ernorg/monorepo/commit/558dad0533a5e612439f96382da7c76163e721ad))
* **platform:** correct formatting in locales.rb for Chinese language entry ([2896749](https://github.com/ernorg/monorepo/commit/2896749192bf07d73b3bc54520602cd9a36f50f1))
* **platform:** format MockSparkPool and make MockERC20.burn virtual ([463a4ae](https://github.com/ernorg/monorepo/commit/463a4ae699f5bfddc091e65a24603abbdf0ca6de))
* **platform:** guard anonymous logs and use balance deltas in fuzz tests ([c064fd1](https://github.com/ernorg/monorepo/commit/c064fd1c22a8b709a6c0e3d4dd3e870ed25293a0))
* **platform:** guard unset rate pairs in MockDex ([b16c546](https://github.com/ernorg/monorepo/commit/b16c5467114fe9453cc8594fc3ee6d2b5cec5959))
* **platform:** pin exact revert selector in transferFrom test ([dacf914](https://github.com/ernorg/monorepo/commit/dacf9142dc4f8b9897202e60b9438ef7971f1055))
* **platform:** remove unused variables in fuzz tests ([1d5f428](https://github.com/ernorg/monorepo/commit/1d5f428e392b723d819f108586cb05340b430e9c))
* **platform:** replace last remaining hardcoded fee calculation ([bf70a19](https://github.com/ernorg/monorepo/commit/bf70a195b7bf8bf0d85766adf5cb293310b0869a))
* **platform:** restrict MockAToken.mint to pool-only access ([abd1001](https://github.com/ernorg/monorepo/commit/abd10015f140031c7e59af1d3ee3a0b14d4bb092))
* **platform:** revert unintended v1 fork test changes ([d76e4bd](https://github.com/ernorg/monorepo/commit/d76e4bd7d8d9ddba8567f4f20aebb59e6a913b27))
* **platform:** stabilize monorepo checks and bot admin responses ([c6b3a69](https://github.com/ernorg/monorepo/commit/c6b3a6912e0e183dfc0b850fb01630610b82b05e))
* **platform:** update EIP-165 tests for new Provider constructor signature ([6bf071a](https://github.com/ernorg/monorepo/commit/6bf071ab9572e8eca3b349f4eb739d533da0e248))
* **platform:** update HodlProvider for current Provider API ([63eb244](https://github.com/ernorg/monorepo/commit/63eb244678cda5fd4e0e9c1d8c7349c0538134e4))
* **platform:** update provider snapshots after rebalance ([36ddf3c](https://github.com/ernorg/monorepo/commit/36ddf3cff130e9d208e5de9b3ed6a2a952c24272))
* **platform:** update test constructors for extended Provider signature ([1886365](https://github.com/ernorg/monorepo/commit/1886365cec4567d012a70d4674a00e3487a01fcf))
* **platform:** use AccessControl instead of Ownable for rescue authorization ([766f512](https://github.com/ernorg/monorepo/commit/766f51246f42aa4741e5be7ae83410fb6ded2132))
* **platform:** use ERC165Checker for consistent InvalidProvider errors ([2a32861](https://github.com/ernorg/monorepo/commit/2a328610baa8565ca5b41ab16c0b852884d20501))
* **platform:** use explicit init flag for provider snapshot checks ([e7c7a9c](https://github.com/ernorg/monorepo/commit/e7c7a9c489696b702ede0ea9a2076de38fc2ffb1))
* **platform:** use self-contained MockSpToken to avoid V1 cross-compilation conflict ([686a5ba](https://github.com/ernorg/monorepo/commit/686a5baae3b1c401cd18778d5307189b39f54b0d))
* **platform:** use totalDeposited for withdrawal proportional calc ([1cca20f](https://github.com/ernorg/monorepo/commit/1cca20fa90b4c9934a7082d78a12c901cf467f67))
* **security:** update @modelcontextprotocol/sdk from 1.25.3 to 1.26.0 ([dd2aa75](https://github.com/ernorg/monorepo/commit/dd2aa75b709c2d14c16e736ea3364b6564dcd8a5))
* **security:** update axios from 1.13.3 to 1.13.5 ([db1c60d](https://github.com/ernorg/monorepo/commit/db1c60d86633c0d6b57d3199431b8c542952561a))
* **security:** update fast-xml-parser from 5.3.4 to 5.3.8 ([7dfcf5a](https://github.com/ernorg/monorepo/commit/7dfcf5a96f64c593bad18a46f759b3bf2530b168))
* **security:** update tar from 6.2.1 to 7.5.7 ([02160d5](https://github.com/ernorg/monorepo/commit/02160d566c4024927753abebdb79c95489f8373a))
* **tools-api:** relax auth token adapter typing for better-auth ([b4fe38a](https://github.com/ernorg/monorepo/commit/b4fe38a58655ed857ff2236200a361924285263c))
* **tools-api:** remove localhost fallback from allowed origins ([278ca9e](https://github.com/ernorg/monorepo/commit/278ca9efe2d5511d0411a655cd8a52fbb6a50969))
* **tools-web:** remove localhost from CSP and add security headers ([e38b51a](https://github.com/ernorg/monorepo/commit/e38b51a15d0aee2324134650b27e5790776dfc7e))


### Performance Improvements

* **ernesto-bot:** enable Anthropic prompt caching for system prompt ([9a2cd11](https://github.com/ernorg/monorepo/commit/9a2cd1152fd495c84d6be7e8915afd1812124441))
* **ernesto-bot:** enable Anthropic prompt caching for system prompt ([87a3af8](https://github.com/ernorg/monorepo/commit/87a3af8e0a0dcad343efe681d6e9d50bb3b6257d))

## [1.21.0](https://github.com/ernorg/monorepo/compare/v1.20.0...v1.21.0) (2026-02-25)


### Features

* **contracts:** define top-level Vault and Provider ABIs for V2 ([3833be3](https://github.com/ernorg/monorepo/commit/3833be3755e41fab0692c63115cba60fe19f92c8))
* **ernesto-bot:** Anthropic API + ToolSearchProcessor ([14d1b5d](https://github.com/ernorg/monorepo/commit/14d1b5d6cde4ea9bbd1d6ff4120486658469ae2a))
* **ernesto-bot:** switch to Anthropic API + ToolSearchProcessor ([1fbf9be](https://github.com/ernorg/monorepo/commit/1fbf9be5050c8dab90a964b61dd131feef0a21f4))
* **platform:** add Provider abstract base contract (ERN-336) ([1a2d2a5](https://github.com/ernorg/monorepo/commit/1a2d2a5847995ef266e46165bd306cb3dddd506f))
* **platform:** add RewardStreaming mixin with Synthetix-style streaming ([ac7a2c1](https://github.com/ernorg/monorepo/commit/ac7a2c1f54c6ccb33f96725ba57fdf61330ea0b1))
* **platform:** add Slither static analysis to V2 contracts CI ([92ae93c](https://github.com/ernorg/monorepo/commit/92ae93cdd9b6732b3c08cab983f85cdb084a5085))
* **platform:** implement RewardStreaming mixin (ERN-388) ([245fa4b](https://github.com/ernorg/monorepo/commit/245fa4b694f20ab790223ed482dd8fadf094a1dc))
* **tools-api:** add structured user profiles with OAuth auto-discovery ([0e513c2](https://github.com/ernorg/monorepo/commit/0e513c213d3774b413e4f30aa5d36b412467bda5))


### Bug Fixes

* **config:** address CodeRabbit review feedback on worktree scripts ([fc25921](https://github.com/ernorg/monorepo/commit/fc2592194f1c6f46d77b1a0f2326400094230eab))
* **config:** address review feedback and remove 1Password references ([94b90a5](https://github.com/ernorg/monorepo/commit/94b90a538aa664efb2025afddd0900bd422af9bc))
* **config:** fetch and use origin/main when creating worktrees ([e77bb44](https://github.com/ernorg/monorepo/commit/e77bb445609bfa0010448d599fed75e5e8f1cb1b))
* **config:** restore encrypted .env files and fix Vercel builds properly ([f3c3536](https://github.com/ernorg/monorepo/commit/f3c3536bbce7c58c2e83ad0dedbc6d490b3bac29))
* **config:** standardize DOTENV_PUBLIC_KEY naming across development credential files ([b003ac8](https://github.com/ernorg/monorepo/commit/b003ac8679045ae52736161d484e235cbac90a7c))
* **config:** support zsh sourcing and auto-cd in worktree script ([49847f3](https://github.com/ernorg/monorepo/commit/49847f3fff5358172ad880554d67e7c98dbaed56))
* **config:** update set-dev-secret usage and remove app-level script ([cf9c5f9](https://github.com/ernorg/monorepo/commit/cf9c5f996a0920f48af4e8b914a52dfde1417e5d))
* **contracts:** align IVault naming with spec (Synthetix conventions) ([12d87dc](https://github.com/ernorg/monorepo/commit/12d87dcf0a16a3086015c4f8453dafa6156776ef))
* **contracts:** restore ERC4626 on Vault — only Providers are non-ERC4626 ([48788e6](https://github.com/ernorg/monorepo/commit/48788e6a0b8026b1721d5b79082d6d9b74b19da3))
* **ernesto-bot:** add missing @ai-sdk/anthropic dependency ([4d52638](https://github.com/ernorg/monorepo/commit/4d526381f29565ac0f88d006c1e1648c1871fbff))
* **ernesto-bot:** add packages/shared to Railway watchPatterns ([57f3510](https://github.com/ernorg/monorepo/commit/57f35101b39bdbc4b24c8f72f12e33e113e6f98a))
* **ernesto-bot:** broaden rate-limit detection regex ([acf68f2](https://github.com/ernorg/monorepo/commit/acf68f28b449f721014f5f61d504e2932a24196c))
* **ernesto-bot:** correct stale rate-limit fallback message ([0c36022](https://github.com/ernorg/monorepo/commit/0c360220f89f55f8ea56732c97f3542b14ac9e48))
* **ernesto-bot:** fix tool loading UX and add API resilience ([fd6de26](https://github.com/ernorg/monorepo/commit/fd6de2697fdf0d13565ca9da8146bc88a8aa6712))
* **ernesto-bot:** guide bot to use get-sql-insight for PostHog queries ([3de5a47](https://github.com/ernorg/monorepo/commit/3de5a4780be6d7705b4f990d7f449730787f0ab2))
* **ernesto-bot:** improve resilience, tool guidance, and cleanup ([3472254](https://github.com/ernorg/monorepo/commit/3472254595befe759eaca4c7db07b5bdcd604459))
* **platform:** address CodeRabbit review findings ([69a4e50](https://github.com/ernorg/monorepo/commit/69a4e50bef7f40a6ae04dfccfba599f4104c92ca))
* **platform:** address PR review feedback on slither config ([7ecc328](https://github.com/ernorg/monorepo/commit/7ecc3289ce180367cfaa2b2ac93400b4f24a6979))
* **platform:** address review comments on v2 contract scripts ([047a8b9](https://github.com/ernorg/monorepo/commit/047a8b94fab5b1c0f676e9ce6ea6b94133e037cf))
* **platform:** address review feedback on RewardStreaming ([fcf3437](https://github.com/ernorg/monorepo/commit/fcf34370168d4190308fa151493276572e09375b))
* **platform:** apply CEI pattern to Provider deposit/withdraw ([f168247](https://github.com/ernorg/monorepo/commit/f168247648c853f548efd10bec5e8ba7a8d8bbd7))
* **platform:** exclude additional false positive slither detectors ([d24f5fa](https://github.com/ernorg/monorepo/commit/d24f5facd896d2c54673357646b9ef4080557758))
* **platform:** exclude known false positive detectors from slither ([995f851](https://github.com/ernorg/monorepo/commit/995f85106f7459dbf912481e3af24a61055b353f))
* **platform:** forge fmt trailing blank line in RewardStreamingTest ([c0d44ba](https://github.com/ernorg/monorepo/commit/c0d44baa0f44516689eadbf1273e79c697e83fe6))
* **platform:** install Soldeer deps before slither action ([6909bb5](https://github.com/ernorg/monorepo/commit/6909bb5fb5653d0225b98982bd83642ba5fb80f5))
* **platform:** load .env.local overrides in bin/dev ([c88cf18](https://github.com/ernorg/monorepo/commit/c88cf18cbc6767630d9f877a4bc5926df9864a55))
* **platform:** load .env.local overrides in bin/dev ([b76e50c](https://github.com/ernorg/monorepo/commit/b76e50cdef7769a6961aa8c1a25f817ce8a6014b))
* **platform:** move slither suppression to the division line ([fead44a](https://github.com/ernorg/monorepo/commit/fead44a0cfe17caefff2beb8c84b162e6aa1b261))
* **platform:** place slither suppression before function definition ([792ca2b](https://github.com/ernorg/monorepo/commit/792ca2bc99cd577f500f356cd5f13d8ea7b60532))
* **platform:** restore wagmi output() in v1 Shared.sol for Mainnet deploy ([beded9d](https://github.com/ernorg/monorepo/commit/beded9d57ebf2c9b0c9ce2739fbdf361fefa2e1f))
* **platform:** tighten tinyWBTC fuzz test tolerance to &lt;=1% ([fec9158](https://github.com/ernorg/monorepo/commit/fec9158681285bc616edd26f9eeefc3e1d747ac2))
* **platform:** use inline slither suppression for divide-before-multiply ([c5d1e6b](https://github.com/ernorg/monorepo/commit/c5d1e6b1252a4fd408db7da88e9ff0e1600f091e))
* **platform:** use string format for slither filter_paths ([44bcccb](https://github.com/ernorg/monorepo/commit/44bcccb2b99aa1c2c45375f2348c051e0b3aded7))
* **platform:** use uint64 for fuzz test duration params ([9c00f24](https://github.com/ernorg/monorepo/commit/9c00f2476fa3dae319f6a581be05da857c0a2ee3))
* **tools-web:** handle profile fetch failure and stale labels ([60f2bcd](https://github.com/ernorg/monorepo/commit/60f2bcd1827bf88469f8e91dcd71f7ec61b2342d))
* **tools-web:** trim wallet address before saving ([26e8a3a](https://github.com/ernorg/monorepo/commit/26e8a3a083090428cbf8e1faf1e4c04ca4862aad))

## [1.20.0](https://github.com/ernorg/monorepo/compare/v1.19.0...v1.20.0) (2026-02-24)


### Features

* **docs:** update README ([afe2c3c](https://github.com/ernorg/monorepo/commit/afe2c3c2c65bb0055c889d9747f95b3afbb17247))
* **docs:** update README ([0fa5824](https://github.com/ernorg/monorepo/commit/0fa5824961323d0078adfed52539a6256e61aee8))
* **platform:** add WBTC and rewards distributor addresses to development credentials ([bf2a928](https://github.com/ernorg/monorepo/commit/bf2a928145da3b19597db2c8ef75f3df91574201))


### Bug Fixes

* **cms:** add ca-certificates to production image for S3/R2 uploads ([3fd109a](https://github.com/ernorg/monorepo/commit/3fd109a802cbfd652509b6c34d57545ee5324076))
* **cms:** add preflight data guard and restore down indexes ([2450769](https://github.com/ernorg/monorepo/commit/245076992c6c04db24ad59ac202051639eea8f97))
* **cms:** add serverURL to Payload config to fix CSRF 403 on media uploads ([0b012fc](https://github.com/ernorg/monorepo/commit/0b012fce0d27f8eeb0356160e65a5129d5b26b7d))
* **cms:** use collection-level pages_rels table for team block ([0813bec](https://github.com/ernorg/monorepo/commit/0813becd1531d6ac26a37fe96eebe19b38327b29))
* **cms:** use collection-level pages_rels table for team block ([fd403bb](https://github.com/ernorg/monorepo/commit/fd403bbbc4f23c210bafcb1372b4f1d614421b82))
* **cms:** use runtime env var for serverURL and add explicit CORS/CSRF config ([3949d6f](https://github.com/ernorg/monorepo/commit/3949d6ffc707e58c4efac234fe76242a6690ae76))
* **deps:** bump vulnerable deps at source, remove unnecessary overrides ([4fff365](https://github.com/ernorg/monorepo/commit/4fff365f852825ebc85acea61f5161bb7d6d8d57))
* **deps:** bump vulnerable deps, remove unnecessary overrides ([5b7798e](https://github.com/ernorg/monorepo/commit/5b7798eaf7eafff40dfb8c8c781f893e5ba2615e))
* **deps:** resolve merge conflicts with main ([0f9d2a4](https://github.com/ernorg/monorepo/commit/0f9d2a4b7f079c3702b2b0d241f3343109238f44))
* **docs:** correct typo in platform section of README ([f1539c2](https://github.com/ernorg/monorepo/commit/f1539c2909bbe6f56fbfb168bc2d21b5782a51a8))
* **docs:** fix formatting in platform command section of README ([9ac744f](https://github.com/ernorg/monorepo/commit/9ac744f58c1d68b0aa87355a1e662446e6682295))
* **marketing:** resolve CMS media URLs to absolute for Next.js image optimization ([e4752d4](https://github.com/ernorg/monorepo/commit/e4752d4fc098d8451b9440cc6dbba5f543f1838f))
* **platform:** fall through to mise when rvm use fails ([d3b7fb8](https://github.com/ernorg/monorepo/commit/d3b7fb8ec7f311564edd959a6f67c431cace9c9f))
* **platform:** improve error handling for missing environment variables ([38bb0b8](https://github.com/ernorg/monorepo/commit/38bb0b8ba22802b02993ad357b33c9d5ce9ae169))


### Reverts

* **cms:** remove serverURL/cors/csrf config — 403 was Cloudflare WAF ([f721307](https://github.com/ernorg/monorepo/commit/f72130717ba52efe6c7bbca3db67f99b5c73ebdd))

## [1.19.0](https://github.com/ernorg/monorepo/compare/v1.18.1...v1.19.0) (2026-02-24)


### Features

* **cms:** add auto-translation hook to BlogCategories ([2938e17](https://github.com/ernorg/monorepo/commit/2938e17a156d943eb3df830ababbdc8663968d60))
* **cms:** add auto-translation hook to LegalDocs ([b4d666d](https://github.com/ernorg/monorepo/commit/b4d666d172630730d81eace79a5825368078fa01))
* **cms:** add auto-translation hook to Media ([2e9e523](https://github.com/ernorg/monorepo/commit/2e9e5234470f7599d247ae061d96215538abadcd))
* **cms:** add auto-translation hook to Pages ([6e2b35f](https://github.com/ernorg/monorepo/commit/6e2b35fdc8d1354b409cd061551e3ade7af9c7be))
* **cms:** add reusable translation hook factory ([b358229](https://github.com/ernorg/monorepo/commit/b3582292684aa3150c5d14553650de0fca18fe40))
* **cms:** allow blog-categories and media in translation webhook ([cdea6b2](https://github.com/ernorg/monorepo/commit/cdea6b2376e7e651b0f2faa981fd6a973746ae71))
* **cms:** auto-translate all content collections on publish ([a32a51c](https://github.com/ernorg/monorepo/commit/a32a51c19837f6a1b39a93b1212b261351c5a105))
* **config:** integrate dotenvx for encrypted env management ([aaa95a4](https://github.com/ernorg/monorepo/commit/aaa95a4ab13e10b81be5f90d9deec4421b863664))
* **docs:** add worktree management script and week 1 security assessment documentation ([98682dd](https://github.com/ernorg/monorepo/commit/98682dd388170691c709ad6074b7c0747e866de5))
* **platform:** add rewards distributor address to environment and update related services ([bbfb48d](https://github.com/ernorg/monorepo/commit/bbfb48dfbde11eb4bf847f13d3162150405f3351))
* **platform:** add roles table and update user_roles migration ([69bea64](https://github.com/ernorg/monorepo/commit/69bea646f2ef0ad7079f99391778ea9881db867a))
* **platform:** add roles table and update user_roles migration ([ba5f130](https://github.com/ernorg/monorepo/commit/ba5f13039f712742d904eb0a42c8daf342c47c0b))
* **platform:** add tools URL configuration and enhance iframe embedding with return URL support ([d25814b](https://github.com/ernorg/monorepo/commit/d25814bee4ec48003ffd62285aa2277c75c62a4c))
* **platform:** enforce CSP ([7a451c5](https://github.com/ernorg/monorepo/commit/7a451c59a2a23596994c7fc9e2c888ec3757b85e))
* **platform:** enhance admin contract management UI and update referral config tags ([0f705c4](https://github.com/ernorg/monorepo/commit/0f705c46e806c79780d2c3dc3d059b36d58c35ae))
* **platform:** enhance security and performance by updating middleware and throttling policies ([ba09ea4](https://github.com/ernorg/monorepo/commit/ba09ea4f392b57c71644dcb08a41743f0f737074))
* **platform:** improve error handling for contract address retrieval in environment variables ([18d9796](https://github.com/ernorg/monorepo/commit/18d97963d4585efb969bcab5af4099b2b6e1e1e3))
* **platform:** integrate PostHog analytics and enhance provider structure ([72d6f84](https://github.com/ernorg/monorepo/commit/72d6f842399048d52c3fd4a54c83a8f6f0b595b0))
* **platform:** refactor contract address management and integrate address hooks ([f02f772](https://github.com/ernorg/monorepo/commit/f02f77202fc2657c8d6ffc305fa0cb8a9525cbae))
* **platform:** update contract management by removing address from DB ([c6d3f85](https://github.com/ernorg/monorepo/commit/c6d3f85ed80b2164c63031ed44248615fda8c159))
* **tools-api:** add backfill translations endpoint ([e349d33](https://github.com/ernorg/monorepo/commit/e349d33aca0dd189019148e4c8791c25627d8ebb))
* **tools-api:** switch default translation model to Claude Sonnet 4.6 ([5ed4e70](https://github.com/ernorg/monorepo/commit/5ed4e70c3bff22cc75d2f500a4bbed792b0a5139))


### Bug Fixes

* **cms:** add shared node_modules and hooks dir to Docker build ([57ba4af](https://github.com/ernorg/monorepo/commit/57ba4aff9c71598a525fbdc7b2d020eab5147bd4))
* **cms:** align DB locale enums with shared registry (pt-pt/pt-br) ([32937a9](https://github.com/ernorg/monorepo/commit/32937a97514e2a06b8c1299a9ad609593da94a87))
* **cms:** align DB locale enums with shared registry (pt-pt/pt-br) ([4163d3c](https://github.com/ernorg/monorepo/commit/4163d3ccd603517d25bd7c646d9342baca772aaf))
* **cms:** allow revalidation hooks to run after translation updates ([ba22dc8](https://github.com/ernorg/monorepo/commit/ba22dc874e05ef94c9d41cc58f6488f0f214581f))
* **cms:** clean up tr/vi from published_locale before enum swap ([cca33f2](https://github.com/ernorg/monorepo/commit/cca33f2a5634459038c6843de42a5aaa75221194))
* **cms:** copy ui/brand into Docker runner for Payload CLI config ([6b3104d](https://github.com/ernorg/monorepo/commit/6b3104daf43e6c046a2918ca9d79f74f2bc1dfdd))
* **cms:** pin all payload packages to exact 3.74.0 ([bc07910](https://github.com/ernorg/monorepo/commit/bc0791043a94bd30823d7fa14601cf69326363ba))
* **cms:** use --disable-transpile for payload migrate in Docker ([7c9e925](https://github.com/ernorg/monorepo/commit/7c9e9255a51dabe0b264ec59d6a17ad3bc55e282))
* **cms:** use bun to run payload migrate in Docker container ([2c6576d](https://github.com/ernorg/monorepo/commit/2c6576d26ab82ab57c55cc20b070e7a83dd7b30d))
* **cms:** use CASE in USING clause for enum swap instead of UPDATE ([add47d7](https://github.com/ernorg/monorepo/commit/add47d72057b022ae27b3fa8e7416251809dfb6c))
* **config:** allow Google authorization endpoints in form action policy ([bde6e37](https://github.com/ernorg/monorepo/commit/bde6e371cb63aafa4bd82e8f3b4f72cf77519f7b))
* **config:** allow Google authorization endpoints in form action policy ([f96850c](https://github.com/ernorg/monorepo/commit/f96850cd257a66f57d060292c822bc22da4c18d4))
* **config:** remove encrypted .env files from repo to fix Vercel builds ([09122fe](https://github.com/ernorg/monorepo/commit/09122fed7d51ac4f5ac4b2971230a5a884e43e25))
* **config:** update form action policy to allow additional domains ([5b58b44](https://github.com/ernorg/monorepo/commit/5b58b4494457fa48d016f139b9eeb0f3843ace33))
* **config:** use turbo-ignore to prevent unnecessary Vercel builds ([489e9ff](https://github.com/ernorg/monorepo/commit/489e9ff7e806b11345c7c4c403338752ac7f1bc2))
* **ernesto-bot:** remove --frozen-lockfile from Docker build ([1d39469](https://github.com/ernorg/monorepo/commit/1d3946993031cd09d944f2baefe09596fbaacce2))
* **marketing:** remove encrypted .env from repo to fix Vercel builds ([d22d0d6](https://github.com/ernorg/monorepo/commit/d22d0d6976f0250a3bbc62fe543a5de0456924b5))
* **marketing:** skip dotenvx on Vercel builds to prevent encrypted env vars ([980c2e7](https://github.com/ernorg/monorepo/commit/980c2e76dab5569253906b0223b6bfee0ea5335c))
* **shared:** fix SUPPORTED_LOCALES tuple type cast for strict TypeScript ([4ff6fa1](https://github.com/ernorg/monorepo/commit/4ff6fa1eaac675fe8946178c34bc1e39e78ec5ef))
* **tools-api:** address CodeRabbit review feedback ([f021045](https://github.com/ernorg/monorepo/commit/f0210456080865a1f61bd480f26a8eaabf277d4c))
* **tools-api:** fix backfill nested field extraction and draft status filter ([a8c6c62](https://github.com/ernorg/monorepo/commit/a8c6c62d9533b6896401ccaf9de30f91de598e1f))
* **tools-api:** fix translation task OpenRouter compatibility ([0ac5c62](https://github.com/ernorg/monorepo/commit/0ac5c62f2572289d26c6b1221728c178775ee6ea))
* **tools-api:** fix translation task OpenRouter compatibility and reliability ([4717565](https://github.com/ernorg/monorepo/commit/47175650066fccfb9df93f74ff0eb5ae0fde6455))
* **tools-api:** harden translation prompt to prevent AI hallucinations ([8c095bd](https://github.com/ernorg/monorepo/commit/8c095bd1de87628a5f97896e51c5520e98a49f22))
* **tools-api:** remove --frozen-lockfile from Docker build ([5473511](https://github.com/ernorg/monorepo/commit/5473511e9745057b6959abd598b47a3cdfa376c1))
* **tools-api:** update dist/index.js shim with webhook routes ([c4d32de](https://github.com/ernorg/monorepo/commit/c4d32de939ca9eed12fc480b42787de7203ee71d))
* **tools-api:** use structured JSON output for translations to prevent hallucination ([e437df1](https://github.com/ernorg/monorepo/commit/e437df1ce81a28580c6b1ae280d102a4ef2dfedb))

## [1.18.1](https://github.com/ernorg/monorepo/compare/v1.18.0...v1.18.1) (2026-02-20)


### Bug Fixes

* **tools-api:** enhance content security policy for iframe embedding ([82e6184](https://github.com/ernorg/monorepo/commit/82e6184369099e6467912aed845bf330840dd417))
* **tools-web:** allow localhost frame ancestor over http ([0a2fb82](https://github.com/ernorg/monorepo/commit/0a2fb82d1cbe563bfe3d6e44ff7a2cde3c842429))

## [1.18.0](https://github.com/ernorg/monorepo/compare/v1.17.1...v1.18.0) (2026-02-20)


### Features

* **tools-web:** add iframe embedding controls and embed mode ([a90b6c3](https://github.com/ernorg/monorepo/commit/a90b6c39e4a987f8930b9ff0f3539029ec171b31))


### Bug Fixes

* **marketing:** ship favicon svg as static file ([96509df](https://github.com/ernorg/monorepo/commit/96509dfa3bb9eb52b719dcf936abb2a3db3c7d0d))

## [1.17.1](https://github.com/ernorg/monorepo/compare/v1.17.0...v1.17.1) (2026-02-20)


### Bug Fixes

* **cms:** align standalone copy path with startup resolution ([766d12c](https://github.com/ernorg/monorepo/commit/766d12c5def1d15a338540d684c9b15f9290cce7))
* **cms:** choose standalone entrypoint by next module path ([5a9f25a](https://github.com/ernorg/monorepo/commit/5a9f25ad88b0ad3ec17c940ab7a2e653f713f3e5))
* **cms:** copy static assets for root standalone server ([c0aaead](https://github.com/ernorg/monorepo/commit/c0aaeadf77c1545bf249afcd8d5d8e32dde73ee5))
* **cms:** copy static assets relative to standalone server.js dir ([a45ae05](https://github.com/ernorg/monorepo/commit/a45ae05b8ce2da92063b9c82acace243becc0d6d))
* **cms:** expose next module for standalone server ([9b5661e](https://github.com/ernorg/monorepo/commit/9b5661e0d38c0c9900674e2549b8d4ae93e4e846))
* **cms:** include runtime node_modules for standalone server ([2f4924c](https://github.com/ernorg/monorepo/commit/2f4924c6cdd593518b5eb9ddaeef9660b613a7e7))
* **cms:** run standalone server with node runtime ([740b406](https://github.com/ernorg/monorepo/commit/740b406ef823d2248a1542bb062dde04098ee796))
* **cms:** search common standalone entrypoint paths ([6e8bb7e](https://github.com/ernorg/monorepo/commit/6e8bb7ec598f3afa1be5d3ca2edd54514c13eabe))

## [1.17.0](https://github.com/ernorg/monorepo/compare/v1.16.0...v1.17.0) (2026-02-20)


### Features

* **marketing:** redesign OG image with brand icon and improved layout ([a1245e7](https://github.com/ernorg/monorepo/commit/a1245e7fbded4f74cd823130babb67376e7306f4))
* **marketing:** redesign OG image with warm orange gradient and Clash Grotesk font ([ba71dcf](https://github.com/ernorg/monorepo/commit/ba71dcf2b7b84f51ce48cd6d3a7969f44b06080d))


### Bug Fixes

* **cms:** add logo transitive deps for Docker build resolution ([24c5104](https://github.com/ernorg/monorepo/commit/24c51044db6e9b152a26852af908b07d7b4af236))
* **cms:** bust Docker cache to force full rebuild ([ec5b7a1](https://github.com/ernorg/monorepo/commit/ec5b7a1215db969184fa7459a485ccc4a5272df6))
* **cms:** copy ui node_modules into Docker builder stage ([de28bca](https://github.com/ernorg/monorepo/commit/de28bca135639d01f272ac1e2c75e74a17d742c5))
* **cms:** use direct ui/logo import to avoid barrel dependency resolution ([7f5fc69](https://github.com/ernorg/monorepo/commit/7f5fc69a65c83c4f5ca9e1051d8dd42d65315e3a))
* **config:** add build step to tools-api, fix CMS frozen lockfile ([1ca1776](https://github.com/ernorg/monorepo/commit/1ca1776a3e9e009c1be2046f6605e05b5463b7d2))
* **config:** use bun instead of npm to install turbo in Dockerfiles ([625b9ab](https://github.com/ernorg/monorepo/commit/625b9ab65d952ccda2d7f245eda55c3308536e5d))
* **marketing:** revert metadataBase to siteConfig.url — VERCEL_URL is behind auth ([0183263](https://github.com/ernorg/monorepo/commit/018326331c1d22d14f76f69157c8bf217545cb78))
* **marketing:** use font-sans for hero subtitle and FAQ questions ([60d0011](https://github.com/ernorg/monorepo/commit/60d0011a8f141137f481e24670321b49f097f686))
* **marketing:** use relative path for OG image URL to prevent double slash ([c1e0eb5](https://github.com/ernorg/monorepo/commit/c1e0eb5df16a5152fbc6c5dccb3247838ce50305))
* **marketing:** use Vercel preview URL for metadataBase on preview deployments ([1de96a4](https://github.com/ernorg/monorepo/commit/1de96a4f91cb17836fa35c103f2aa02e3adf0ba3))
* **marketing:** use VERCEL_URL for metadataBase so OG images resolve to the current deployment ([e0a2c04](https://github.com/ernorg/monorepo/commit/e0a2c0463849bfcbff6f626fda7f73fb6c340877))

## [1.16.0](https://github.com/ernorg/monorepo/compare/v1.15.3...v1.16.0) (2026-02-19)


### Features

* **marketing:** replace HelpScout Beacon with Featurebase Messenger ([5768b5d](https://github.com/ernorg/monorepo/commit/5768b5d8bef2225f65b646c2f76dc4524cd86e49))


### Bug Fixes

* **cms,marketing:** add on-demand revalidation for legal docs ([e4373e2](https://github.com/ernorg/monorepo/commit/e4373e21a2c17f6ab54edefbe0f1deb6f6dd711e))
* **config:** add missing docs workspace to Dockerfiles ([f94a2d8](https://github.com/ernorg/monorepo/commit/f94a2d8aa8f4ac93a55942bba4a2ab4e4f57f0fd))
* **marketing:** add required appId to Featurebase boot config ([3327836](https://github.com/ernorg/monorepo/commit/3327836c9091e0a3639da310d312e5bde21d8a45))
* **marketing:** add resolveLocale to locale-dependent components ([9d8cf18](https://github.com/ernorg/monorepo/commit/9d8cf18b204005e596a0e1b0757657fd9fe48206))
* **marketing:** display pt-PT as "PT" and widen language switcher dropdown ([9c5f448](https://github.com/ernorg/monorepo/commit/9c5f44809e500618bd7aa12163d3945c5a000502))
* **marketing:** fix Featurebase SDK not loading due to Script id conflict ([cd686bc](https://github.com/ernorg/monorepo/commit/cd686bc694f1330477f8df345bf6e0aef0104621))
* **marketing:** mirror hero image in RTL for text contrast ([0da4720](https://github.com/ernorg/monorepo/commit/0da4720878b9adfae968fe4d135bf8c3d5321de0))
* **marketing:** normalize Portuguese locale resolution ([af5fa3e](https://github.com/ernorg/monorepo/commit/af5fa3e5fe2ac47b32099303641c837a03394cc5))
* **marketing:** re-export hero images at q95 for better quality ([b8fdb8a](https://github.com/ernorg/monorepo/commit/b8fdb8a9aba73fcadd918590539425bde1d6357f))
* **tools-api:** improve type safety in seed-translations locale filter ([7c87ca3](https://github.com/ernorg/monorepo/commit/7c87ca31fe05dea11e4131879e427dbf91a78fba))
* **tools-api:** normalize locale matching for translation reads ([2b1b209](https://github.com/ernorg/monorepo/commit/2b1b209ce51d13b4762b6b757853e92560dba693))

## [1.15.3](https://github.com/ernorg/monorepo/compare/v1.15.2...v1.15.3) (2026-02-18)


### Bug Fixes

* **ernesto-bot:** escape linear title markdown before linkifying ([841a9f6](https://github.com/ernorg/monorepo/commit/841a9f698795acd92938ccbcbac6cf7c56a0ed37))
* **ernesto-bot:** link linear issue title in replies ([522ec99](https://github.com/ernorg/monorepo/commit/522ec994df320d2b3e6bcf5855ec6dd71296a631))

## [1.15.2](https://github.com/ernorg/monorepo/compare/v1.15.1...v1.15.2) (2026-02-18)


### Bug Fixes

* **cms:** use shared Ern icon and favicon in admin ([c14899e](https://github.com/ernorg/monorepo/commit/c14899e49ad25e79be0f0348a2b8590006fdb9c8))

## [1.15.1](https://github.com/ernorg/monorepo/compare/v1.15.0...v1.15.1) (2026-02-18)


### Bug Fixes

* **config:** replace deprecated jq --argfile with --slurpfile in sync workflow ([067de70](https://github.com/ernorg/monorepo/commit/067de704ca8e8979b1d5dcd61d8d63b5c079d9e4))
* **deps:** regenerate lockfile to fix Railway build ([3424d5f](https://github.com/ernorg/monorepo/commit/3424d5f5ebe04e33bcdc24ec8edbcfadac23f467))
* **marketing:** add [locale] route segment for next-intl routing ([1078028](https://github.com/ernorg/monorepo/commit/1078028bf810be9b8719eaeee3194fe6139557cc))
* **marketing:** fallback to local messages when translations DB is empty ([1d19912](https://github.com/ernorg/monorepo/commit/1d1991207a06a7fe1c018dcd916585e6b91acb3c))
* **marketing:** restore middleware.ts for next-intl compatibility ([d3281e0](https://github.com/ernorg/monorepo/commit/d3281e04b55fd52d4c20359c5083c75881a56649))
* **tools-api:** add dist/index.js shim for Railway start command ([cf1407f](https://github.com/ernorg/monorepo/commit/cf1407f8ad316073f7773e1657336cb40fe33c2d))
* **tools-api:** copy shared package into Docker build and runtime stages ([4e515b5](https://github.com/ernorg/monorepo/commit/4e515b542b9c85424e89cfe617ed4f7c2a93da65))
* **tools-api:** correct Trigger.dev project ref ([fb9b9db](https://github.com/ernorg/monorepo/commit/fb9b9db72c95810d8d4eeb7e687ff136450eb926))
* **tools-api:** include shared package node_modules in Docker build ([74afbdd](https://github.com/ernorg/monorepo/commit/74afbdd7c412d5cd79a01484b8c132fd6a000b4e))
* **tools-api:** recreate shared workspace symlink in Docker runner stage ([202660f](https://github.com/ernorg/monorepo/commit/202660f646a4cc6c928e360f42e8e20c608d3a15))
* **tools-api:** revert trigger.config.ts to correct Ern project ref ([a03be4d](https://github.com/ernorg/monorepo/commit/a03be4d2da7ec1fac8bbac2e2911dac3a97c6918))
* **tools-api:** run TypeScript source directly in Docker ([44b4f5f](https://github.com/ernorg/monorepo/commit/44b4f5f3911cb4b26bb2b76af7edbe89149c2d3b))
* **tools-api:** use bun to run TS source in start script ([898ace0](https://github.com/ernorg/monorepo/commit/898ace0451d4bcaf5aa10063964e5130dfdbbacb))


### Reverts

* **marketing:** remove middleware.ts, proxy.ts is correct for Next.js 16 ([9f82d09](https://github.com/ernorg/monorepo/commit/9f82d09375d6d8d00af20904945f75e2747be596))

## [1.15.0](https://github.com/ernorg/monorepo/compare/v1.14.2...v1.15.0) (2026-02-18)


### Features

* **config:** add GitHub Action to auto-sync translations on push ([082e095](https://github.com/ernorg/monorepo/commit/082e095f0a6c549c5a633a671858d0bc660efaec))
* **config:** detect deleted keys and branch in sync workflow ([35d37fc](https://github.com/ernorg/monorepo/commit/35d37fce96e7aa8583127bb2d7b7e9b696b7dd24))
* **ernesto-bot:** improve auth context and linear issue responses ([3af7c9a](https://github.com/ernorg/monorepo/commit/3af7c9a648011f605333ee1ba27def674ed2d173))
* **ernesto-bot:** use sonnet default model and observability cleanup ([e490cfb](https://github.com/ernorg/monorepo/commit/e490cfbe8c5abd73515f5f7bc9a00eef3a33f042))
* **marketing:** migrate from Paraglide to next-intl ([8c9328b](https://github.com/ernorg/monorepo/commit/8c9328b237333870172afc378d195b25d24021a5))
* **tools-api:** add auth integrations and telegram-based bot authorization ([27460c2](https://github.com/ernorg/monorepo/commit/27460c20a33f31b51c64c85082c7735b5fff24ff))
* **tools-api:** add daily translations drift-check scheduled task ([e96351f](https://github.com/ernorg/monorepo/commit/e96351f7dabb2abcdfbad6dc58508394e768f858))
* **tools-api:** add Drizzle ORM schema and migrations ([6a0d6a6](https://github.com/ernorg/monorepo/commit/6a0d6a661bde2621a287ef640d4b3f2882f8579a))
* **tools-api:** add export-translations-to-git Trigger.dev task ([d04bb3b](https://github.com/ernorg/monorepo/commit/d04bb3bc579b206b9ebac47c10ed0238d1a7e564))
* **tools-api:** add key pruning and branch plumbing to sync pipeline ([a301817](https://github.com/ernorg/monorepo/commit/a3018178229c3a633edbf6ab95facac2324a5222))
* **tools-api:** add POST /api/translations/export endpoint ([134ee09](https://github.com/ernorg/monorepo/commit/134ee0919eb969f55139a2d9ced6af6ca8e27118))
* **tools-api:** add POST /jobs/translations/sync endpoint ([e45c8f9](https://github.com/ernorg/monorepo/commit/e45c8f9b8cfb951d0d47d4de6ac8d7a77a1cd627))
* **tools-api:** add sync-marketing-translations Trigger.dev task ([eb5cc41](https://github.com/ernorg/monorepo/commit/eb5cc412f0b6ffa23f72e0207156ce19550afc55))
* **tools-api:** add translation management API and translation jobs ([dcbf831](https://github.com/ernorg/monorepo/commit/dcbf831ddaf0b7f850e1a29217eeab188775e356))
* **tools-api:** export sync-marketing-translations task ([f3c234e](https://github.com/ernorg/monorepo/commit/f3c234e956a0d1e3f304e55f3d4c11e21ffe108d))
* **tools-api:** extract shared createHttpError utility ([90b1714](https://github.com/ernorg/monorepo/commit/90b1714fa24572db22503cb904461ab74fe43849))
* **tools-api:** extract shared requireSession middleware ([0837a35](https://github.com/ernorg/monorepo/commit/0837a3502b65fc03c0ea43f63abe1764baf5d42d))
* **tools-api:** extract shared toHeaders utility ([2f731b2](https://github.com/ernorg/monorepo/commit/2f731b283d82231926ac120fabfb114917caca33))
* **tools-api:** extract shared verifyBearerSecret with timingSafeEqual ([00f2e1d](https://github.com/ernorg/monorepo/commit/00f2e1d52cc2b8011bebcef249d478865042d233))
* **tools-api:** migrate translation routes to database-backed CRUD ([32da0f4](https://github.com/ernorg/monorepo/commit/32da0f4aaed581f95de2583e5f9981e5ac11ce51))
* **tools-web:** add Export to Git button for bidirectional sync ([bc4d13b](https://github.com/ernorg/monorepo/commit/bc4d13beec9eb816bb4faa91af6023a2728c3d4e))
* **tools-web:** add translation management interface ([863e683](https://github.com/ernorg/monorepo/commit/863e6830152106a68286d1e617640f8a4e1ab64a))
* **tools-web:** rebuild translation editor for instant DB saves ([53c628a](https://github.com/ernorg/monorepo/commit/53c628a164bda4af7ef1a73d55bb88d416c56f52))
* **tools-web:** redesign auth page with cleaner layout and updated brand color ([3dec179](https://github.com/ernorg/monorepo/commit/3dec179eaed4a8422e146f841af170a3b22f7ff4))
* **tools-web:** redesign minimalist login experience ([30c0cd6](https://github.com/ernorg/monorepo/commit/30c0cd6641e699732ba50f27c979f3326d3ec1f3))


### Bug Fixes

* **config:** harden auth integrations and bot linking flow ([02cfe5f](https://github.com/ernorg/monorepo/commit/02cfe5f5e209911e76429dc2c05d1ee55c4a7767))
* **config:** harden Trigger.dev deploy workflow ([7dba739](https://github.com/ernorg/monorepo/commit/7dba739e7a69c71756efe7eeb56368537c7a302c))
* **ernesto-bot:** handle memory resource mismatch failures ([e6b0409](https://github.com/ernorg/monorepo/commit/e6b0409e4982275c3a47d6475bc8b3928e3328e4))
* **ernesto-bot:** simplify mastra defaults and message processing ([03839ff](https://github.com/ernorg/monorepo/commit/03839ff20f7466aa25fa5d0da644fef45aa6ed2f))
* **ernesto-bot:** simplify mastra defaults and remove tool router ([dd427f0](https://github.com/ernorg/monorepo/commit/dd427f083be43468ae77c3a8b2fee55b113aad91))
* **ernesto-bot:** use email-based memory identity ([de970be](https://github.com/ernorg/monorepo/commit/de970be21857c0cf0e281ce66864c8af47609869))
* **ernesto-bot:** use Mastra native model routing for observational memory ([a044b7f](https://github.com/ernorg/monorepo/commit/a044b7f38d60d2e4b9e9d5680db8686d47a5c63b))
* **marketing:** add dev default for REVALIDATION_SECRET env var ([09938a8](https://github.com/ernorg/monorepo/commit/09938a8cdeaeb50a4728db4c2e8072c81c61d4db))
* **marketing:** align .env.example secret with hardened default ([ffa8afd](https://github.com/ernorg/monorepo/commit/ffa8afdae4d903f01686c0dfee863d87df4e8de3))
* **marketing:** harden revalidation secret default ([0c5eb98](https://github.com/ernorg/monorepo/commit/0c5eb98cb3be6fbd6726f9599a21ddeb70f15434))
* **marketing:** pass resolved locale to translations ([421235c](https://github.com/ernorg/monorepo/commit/421235c92a32fe64a4bc3ebb51ba3431dda1efb8))
* **marketing:** preserve URL hash on locale switch ([b62ffee](https://github.com/ernorg/monorepo/commit/b62ffeea649fc404bc628b667c57609144038b9f))
* **marketing:** warn when revalidation secret uses default value ([fe16ad6](https://github.com/ernorg/monorepo/commit/fe16ad6bf7ceb489e29835c88492b3d1e1fc25d8))
* **tools-api:** add translation submit conflict checks ([e1d0e6b](https://github.com/ernorg/monorepo/commit/e1d0e6b71beeb4623fc34c06105a75b37dae49b4))
* **tools-api:** address CodeRabbit review feedback ([e7416b9](https://github.com/ernorg/monorepo/commit/e7416b981653280013d14326ed985815983763b0))
* **tools-api:** address CodeRabbit review feedback ([ecebe61](https://github.com/ernorg/monorepo/commit/ecebe61a9d283e79b090ab258c69613f3e3d1cb7))
* **tools-api:** address CodeRabbit review findings ([f1eff46](https://github.com/ernorg/monorepo/commit/f1eff46e5136e79821b3a0095baa599906965bc3))
* **tools-api:** align local imports with @ alias ([69ac0e8](https://github.com/ernorg/monorepo/commit/69ac0e84fe4e460a453b6082e38c78a0b1985693))
* **tools-api:** allow env overrides for translations repo ([54e53ec](https://github.com/ernorg/monorepo/commit/54e53ec7fddae816313ad5f3aab5ecf92132392f))
* **tools-api:** alphabetize env example translation keys ([6322516](https://github.com/ernorg/monorepo/commit/63225160e10fa014854692c0be20698efc0f3a97))
* **tools-api:** enforce better-auth domain restrictions ([5f6d726](https://github.com/ernorg/monorepo/commit/5f6d726a6fc5b16716827f43e6288caecf2391cc))
* **tools-api:** guard seed endpoint in production and document env vars ([d749519](https://github.com/ernorg/monorepo/commit/d749519ca664cb83cf91f0c4dbcfed31a31a6589))
* **tools-api:** harden key creation, seed invalidation, and translate flows ([708f51a](https://github.com/ernorg/monorepo/commit/708f51addad05c9ff9fbdf3052afce951c49b075))
* **tools-api:** harden revalidation secret and invalidation worker ([388ed18](https://github.com/ernorg/monorepo/commit/388ed181944f5825f569c4d47d650bb276347fce))
* **tools-api:** lazy DB initialization for Trigger.dev indexing ([be0c878](https://github.com/ernorg/monorepo/commit/be0c878384a4e8eff7e7a4b9280cd0270eb80e9c))
* **tools-api:** persist partial translation results ([7afb06b](https://github.com/ernorg/monorepo/commit/7afb06b428210ec0c8752fa6edcc50f561c72b4f))
* **tools-api:** reuse TOOLS_API_JOBS_SECRET for translation sync ([61cf816](https://github.com/ernorg/monorepo/commit/61cf816a37d13c1dbdb752794d228de4cd899a38))
* **tools-api:** run better-auth migrations on startup ([6d2930b](https://github.com/ernorg/monorepo/commit/6d2930ba68f307121cc5cdcf2700e0c733b98348))
* **tools-api:** use @ aliases for trigger exports ([0d02d6d](https://github.com/ernorg/monorepo/commit/0d02d6da6d20bd8612bfb85ab06236ead0be1bfe))
* **tools-web:** align sidebar logo and update theme toggle icon ([0c8ca30](https://github.com/ernorg/monorepo/commit/0c8ca307effe2c5a2285c421beef3e3f124932dc))
* **tools-web:** apply race-condition guards and log fetch failures ([6db4914](https://github.com/ernorg/monorepo/commit/6db491455443b23a0dc35ae047aaa062587866d0))
* **tools-web:** commit remaining sidebar and API client updates ([5bee448](https://github.com/ernorg/monorepo/commit/5bee448d890570eff32f5488f1bd210bff3acb31))
* **tools-web:** prevent losing edits during save and reduce re-renders ([7ac9f80](https://github.com/ernorg/monorepo/commit/7ac9f80e2aa5df99e4b6f9e0cbd3fdb8f1eff906))
* **tools-web:** refresh translations after submit ([fa74e5f](https://github.com/ernorg/monorepo/commit/fa74e5f26dbc8081405830a1a21c5c00f053c3fa))
* **tools-web:** remove dashboard shell and polish integrations flow ([d35ad2d](https://github.com/ernorg/monorepo/commit/d35ad2dff2028f09cdf473bd23735072803c897f))
* **tools-web:** repair sidebar logo and user menu interactions ([ff08c0c](https://github.com/ernorg/monorepo/commit/ff08c0cb7b8899a260848c6366238037c6b44ec4))
* **tools-web:** require oldValue for translation submits ([f8eed7b](https://github.com/ernorg/monorepo/commit/f8eed7be2853938b72846d731f82de731e33eeda))
* **tools-web:** simplify logo wrapper and toggle sun icon ([8009d96](https://github.com/ernorg/monorepo/commit/8009d96369d2293a4c15d015eee113a20942fc7b))
* **tools-web:** use absolute callback URLs for social auth redirects ([57147ed](https://github.com/ernorg/monorepo/commit/57147edbed211ca905a6b37097d8085f763dbbd9))
* **ui:** adjust light mode background to warmer off-white ([8a5ec14](https://github.com/ernorg/monorepo/commit/8a5ec146172fe187f81d5f1fded0c45b49d253ce))
* **ui:** equal-height card grid and wider min column size ([f301863](https://github.com/ernorg/monorepo/commit/f301863f7f571c693ebeb4f831470ddf10afa8c3))
* **ui:** make nav user actions resilient ([c34caac](https://github.com/ernorg/monorepo/commit/c34caacfe9995f0201b6c2bb90765781453b0d8b))
* **ui:** move grid-card variable to :root for proper CSS resolution ([c714c97](https://github.com/ernorg/monorepo/commit/c714c976324ec1cd1c5da4d8a447343f4ad451eb))
* **ui:** refine buttons, badges, icons, and integration cards ([1e4a606](https://github.com/ernorg/monorepo/commit/1e4a6060cc7bde4372f58d87c65b92487566cd0f))
* **ui:** remove unused spinner import ([2b87ca4](https://github.com/ernorg/monorepo/commit/2b87ca4c51b62dc9040913c60ce933f040c57ad1))
* **ui:** restructure button variants and improve layout ([6f8450f](https://github.com/ernorg/monorepo/commit/6f8450fbe1a60407f3e88b385f8d13b08e0a5960))
* **ui:** use brand orange for both light and dark mode ([d0fb024](https://github.com/ernorg/monorepo/commit/d0fb0246b1e1be7abb89a7d6f67f50cc31be8a3c))
* **ui:** use simple-icons consistently for all integration card logos ([9b9838e](https://github.com/ernorg/monorepo/commit/9b9838eb51f341a1d50ac0eeef0f10399d814890))

## [1.14.2](https://github.com/ernorg/monorepo/compare/v1.14.1...v1.14.2) (2026-02-12)


### Bug Fixes

* **config:** align tools env defaults with active ports ([51c640b](https://github.com/ernorg/monorepo/commit/51c640bc96243a3b7986ada926e05f8a40327ae8))

## [1.14.1](https://github.com/ernorg/brain/compare/v1.14.0...v1.14.1) (2026-02-11)


### Bug Fixes

* **config:** align railway dockerfiles with tools refactor ([9002c09](https://github.com/ernorg/brain/commit/9002c096db2eb1e5beeca09c0edb410aab2a4d53))
* **config:** stabilize workspace deps and no-test runners ([b63fc4a](https://github.com/ernorg/brain/commit/b63fc4abc93aba0d81f17b474cda3be35af53bdb))
* **ernesto-bot:** preserve existing mastra memory table ids ([b933be7](https://github.com/ernorg/brain/commit/b933be7ce21392728746bad5aacee008c681e6da))

## [1.14.0](https://github.com/ernorg/brain/compare/v1.13.0...v1.14.0) (2026-02-11)


### Features

* **marketing:** consolidate legacy app and standardize instrumentation ([6564e8d](https://github.com/ernorg/brain/commit/6564e8d6a177d850bc8d6bb534d0b1fbf5057c4a))

## [1.13.0](https://github.com/ernorg/brain/compare/v1.12.0...v1.13.0) (2026-02-10)


### Features

* **brain-bot:** add ern_get_fee_info tool for reliable fee queries ([be3e480](https://github.com/ernorg/brain/commit/be3e48059823a71e971b90e7b7dc83ed940f4a6d))
* **brain-bot:** add protocol knowledge context to system prompt ([bff5599](https://github.com/ernorg/brain/commit/bff5599ebdf390b4ef711521d0e243c65114d3aa))
* **brain-bot:** add smart group chat triage for unprompted responses ([6033904](https://github.com/ernorg/brain/commit/6033904c3f522db9a56e1984957463e6514d79b1))


### Bug Fixes

* **brain-bot:** add compactness rule to system prompt to reduce history bloat ([c05483d](https://github.com/ernorg/brain/commit/c05483d8d37e46eed73161ca888ae25abfdeb6f7))
* **brain-bot:** add token limiter to prevent context overflow on busy groups ([eeee4de](https://github.com/ernorg/brain/commit/eeee4de698677f0c16b2816d74f54651a515e1f6))
* **brain-bot:** add ToolCallFilter to strip verbose tool results from history ([7acbebf](https://github.com/ernorg/brain/commit/7acbebfcb4897cfc32479ca674f2ef5c4eb182ec))
* **brain-bot:** detect ernesto calls without username context ([d044948](https://github.com/ernorg/brain/commit/d044948a8cb0a0b398119378f6fc1b1b3e4803d8))
* **brain-bot:** filter write-only EVM tools and improve error logging ([2d66642](https://github.com/ernorg/brain/commit/2d666424bfd6cd56f998a655b7a5ee047eeac77b))
* **brain-bot:** harden context limits and browser payload handling ([10e83d0](https://github.com/ernorg/brain/commit/10e83d0c9c7a758ef9d55ef3600e843454fb0ad7))
* **brain-bot:** only send final step text, not intermediate tool narration ([68eb271](https://github.com/ernorg/brain/commit/68eb2719bb08de44cbe307780b7b78ba54cd3812))
* **brain-bot:** override stale memory preventing tool use in group chat ([00aff21](https://github.com/ernorg/brain/commit/00aff21e013202efe33892ca993e8450ee91107a))
* **brain-bot:** prevent false triggers on company name mentions ([e5b1b90](https://github.com/ernorg/brain/commit/e5b1b90ee43fff15612000eabe1eec3936019b7b))
* **brain-bot:** promote triage logs to INFO level for visibility ([1400990](https://github.com/ernorg/brain/commit/14009907cc05702155d8c6499275697b7b762b84))
* **brain-bot:** reduce memory context to prevent context overflow on busy groups ([2604460](https://github.com/ernorg/brain/commit/2604460db400afe0b05f609d26ce2a8047a8c669))
* **brain-bot:** reduce memory context to prevent stale history issues ([aaa17e8](https://github.com/ernorg/brain/commit/aaa17e896307518200e679962a5b609c3c7c4d97))
* **brain-bot:** restore DMs, cut tool bloat, remove model-specific workarounds ([b31952c](https://github.com/ernorg/brain/commit/b31952c3461195a036b5e36f77874e3dca7a306d))
* **brain-bot:** shorten degen mode command copy ([6216d37](https://github.com/ernorg/brain/commit/6216d37df38cb4ae943fbf2d4e17cc356fd02299))
* **brain-bot:** stop narrating tool debugging and guide fee query approach ([9bf6f8e](https://github.com/ernorg/brain/commit/9bf6f8e2f3e2c81349fb348ce307faf72c379baa))
* **brain-bot:** tighten degen tone and preserve emoji graphemes ([c3cf21d](https://github.com/ernorg/brain/commit/c3cf21de9afb820e30b8a1988313cb42cf5d5935))
* **brain-bot:** update browser tools to Stagehand v3 API and unify model config ([dec1dd3](https://github.com/ernorg/brain/commit/dec1dd32b62c3ad12f8132bab7ad4cef8165de5f))
* **brain-bot:** use bunx instead of npx for EVM MCP server ([23b0463](https://github.com/ernorg/brain/commit/23b04637b49c126e306c46fff598a1c573a76f48))


### Reverts

* **brain-bot:** disable triage — restore addressed-only group behavior ([3311d76](https://github.com/ernorg/brain/commit/3311d76b9ab922e514dd7c17c1a3ba0e3c4e3b78))

## [1.12.0](https://github.com/ernorg/brain/compare/v1.11.0...v1.12.0) (2026-02-09)


### Features

* **brain-bot:** add EVM MCP server for onchain contract reading ([f697623](https://github.com/ernorg/brain/commit/f697623ffa755bb9ab73225d572f34fcaeca2a15))
* **brain-bot:** add per-user degen mode and tone controls ([34fcbea](https://github.com/ernorg/brain/commit/34fcbeadbc920afc3120efe6ad8dc36a09a7b9ed))
* **brain-bot:** replace custom Alchemy tools with official Alchemy MCP server ([aec0949](https://github.com/ernorg/brain/commit/aec094926408b7589caf84f1ec5255251a820248))


### Bug Fixes

* **brain-bot:** fix Telegram text formatting and preserve line breaks ([1d24c90](https://github.com/ernorg/brain/commit/1d24c906f051b8ea221045254c01fc19cab07088))
* **brain-bot:** use bunx instead of npx for Alchemy MCP server ([ce4c5a0](https://github.com/ernorg/brain/commit/ce4c5a0b17bbc006d7084f36bdc9295fa4df459d))

## [1.11.0](https://github.com/ernorg/brain/compare/v1.10.0...v1.11.0) (2026-02-08)


### Features

* **brain-bot:** add conversation continuity and improve untagged message handling ([98703fe](https://github.com/ernorg/brain/commit/98703fe9bad9d140ff9e4c90625730518973e0ba))
* **brain-bot:** overhaul intervention system for natural teammate behavior ([bb52bcb](https://github.com/ernorg/brain/commit/bb52bcb15db0c5765a1406a1a6877346c20e03ba))
* **brain-bot:** smart intervention, prompt rewrite & proactive features ([f26bc69](https://github.com/ernorg/brain/commit/f26bc69305d9d8cfc6b13b8bce2cfef989872ad9))


### Bug Fixes

* **brain-bot:** add GIF candidate selection to avoid cartoon parodies ([f194763](https://github.com/ernorg/brain/commit/f194763be37ebdde2773a916533a64f14efd614b))
* **brain-bot:** address QA findings — timing-safe signatures, intervention wiring, cleanup ([e0f4d12](https://github.com/ernorg/brain/commit/e0f4d12f7c543d61108a4dd602ba65381835f277))
* **brain-bot:** correct triage model default to anthropic/claude-haiku-4.5 ([b3bb0a7](https://github.com/ernorg/brain/commit/b3bb0a797e6ea8eabd86cbd684370c45f3143d8f))
* **brain-bot:** detect "ernesto" by name as bot mention in group chats ([ebead2e](https://github.com/ernorg/brain/commit/ebead2e45f600e7b7ed5c2876f64dd1ec53204cf))
* **brain-bot:** improve GIF search accuracy for specific meme requests ([c2d4ab0](https://github.com/ernorg/brain/commit/c2d4ab06828444f8d672c88dacad0955227e9215))
* **brain-bot:** restore dynamic scheduled messages correctly after restart ([8fb45c3](https://github.com/ernorg/brain/commit/8fb45c339527714c9db10a1005792133944ffa70))

## [1.10.0](https://github.com/ernorg/brain/compare/v1.9.0...v1.10.0) (2026-02-05)


### Features

* **brain-bot:** add trending GIFs and improve search quality ([987afe8](https://github.com/ernorg/brain/commit/987afe8cf5e7287b2dbb95d19ffe21ce9c3ec9a2))


### Bug Fixes

* **brain-bot:** add verbose GIF logging for debugging ([c25207c](https://github.com/ernorg/brain/commit/c25207ce5d4d8b1bd54ac03f9ff165b8b4c77cd5))
* **brain-bot:** address security and QA audit findings ([aea9559](https://github.com/ernorg/brain/commit/aea95599d866883cb63c4a50430ae61237b3f701))
* **brain-bot:** debug GIF tool results and remove spam reactions ([2f66a48](https://github.com/ernorg/brain/commit/2f66a48522069660c62cf57dd045c111df0e9ff5))
* **brain-bot:** extract GIF URL from Mastra payload structure ([44541b2](https://github.com/ernorg/brain/commit/44541b25f072c4545267d7508f92354109ce2abf))
* **brain-bot:** improve GIF search quality ([55d5e64](https://github.com/ernorg/brain/commit/55d5e64fe0bfe69d81f209a33ed2ae8e11261a9b))
* **brain-bot:** properly handle GIF sending ([aad8bca](https://github.com/ernorg/brain/commit/aad8bcab31ec6097c32d3316313c90b00f5f2adc))
* **brain-bot:** rename RuntimeContext to RequestContext for Mastra v1 ([d625662](https://github.com/ernorg/brain/commit/d625662162f574131cd328ec74a35e03a1c6e92d))

## [1.9.0](https://github.com/ernorg/brain/compare/v1.8.0...v1.9.0) (2026-02-05)


### Features

* **brain-bot:** add Alchemy on-chain data tools ([087271f](https://github.com/ernorg/brain/commit/087271f8a043b99291559d1d80730a084752e1d8))
* **brain-bot:** add browser automation tools with Stagehand ([6d0da0a](https://github.com/ernorg/brain/commit/6d0da0a423b4ead7edecc82ad27bcdc7a5536319))
* **brain-bot:** add ERN protocol vault tools ([0e33c97](https://github.com/ernorg/brain/commit/0e33c9739f12d9da6dc140aa9b24ed0c57b06309))
* **brain-bot:** add Exa web search for fast info lookup ([75c39d4](https://github.com/ernorg/brain/commit/75c39d46a68f53eae04c8810d8acb6280405abb9))
* **brain-bot:** add photo and document message handlers ([938faa5](https://github.com/ernorg/brain/commit/938faa5c4a1b5d2e79e8b3589325ed167d985a9b))
* **brain-bot:** add semantic memory with pgvector ([86be5e9](https://github.com/ernorg/brain/commit/86be5e9e4e07ecb175cd5d5f40c2cd8086c738b5))
* **brain-bot:** add structured logger and file download support ([70dce3a](https://github.com/ernorg/brain/commit/70dce3a0a301cb23841369dfa29f5b44df3bda21))
* **brain-bot:** enhance ERN tools with USD formatting and protocol context ([534d7f3](https://github.com/ernorg/brain/commit/534d7f32026d1e4f8a0516928d9c30eaa9ab323b))


### Bug Fixes

* **brain-bot:** lazy evaluate Alchemy URL to prevent undefined at module load ([068ddaa](https://github.com/ernorg/brain/commit/068ddaa816f73a8d7c296852b751ce06eb425b6c))
* **brain-bot:** prevent race conditions in Stagehand session manager ([a876f21](https://github.com/ernorg/brain/commit/a876f2190cf5d61a384f21b913df82a05781f930))
* **brain-bot:** remove model selection log spam ([d6f9ee7](https://github.com/ernorg/brain/commit/d6f9ee7fe85826c33740253114a848e74b9c5785))

## [1.8.0](https://github.com/ernorg/brain/compare/v1.7.0...v1.8.0) (2026-02-04)


### Features

* **brain-bot:** add memory, time tool, and mention-only replies ([d087a11](https://github.com/ernorg/brain/commit/d087a11815a4f1c02e763d29c39b28144cee0c3d))
* **brain-bot:** add per-user working memory and degen personality ([cc0b882](https://github.com/ernorg/brain/commit/cc0b882bc13ed3b1f03e001221902322544c5a59))
* **brain-bot:** dynamic model routing - Gemini for tools, Grok for chat ([4c10280](https://github.com/ernorg/brain/commit/4c10280ed083824b313f146c1afe7a3b56dbd2fd))
* **brain-bot:** give bot identity as Ernesto ([e14216b](https://github.com/ernorg/brain/commit/e14216b8d070da82af54b4eecd2f325acaf841b1))
* **brain-bot:** respond to replies without [@mention](https://github.com/mention) ([a7d6d77](https://github.com/ernorg/brain/commit/a7d6d77270cdd0a7416848b1436d2f76b75a3faf))
* **brain-bot:** security hardening with tests ([8f6d085](https://github.com/ernorg/brain/commit/8f6d0850917f22f2febf8f9f2e0dadc6951c4a86))
* **brain-bot:** update model configuration in .env.example for tool and chat ([34f9b0a](https://github.com/ernorg/brain/commit/34f9b0a819dfe350705ace52e1e6ff60f5299bd6))


### Bug Fixes

* **brain-api:** add Dockerfile, remove nixpacks ([e39cdc2](https://github.com/ernorg/brain/commit/e39cdc283e2492da20149a6ee43b6b524f9c4878))
* **brain-api:** monorepo-aware Dockerfile for repo root context ([53e2547](https://github.com/ernorg/brain/commit/53e2547eb78c8d411af60fd6f29c519e0f0a0218))
* **brain-bot:** explicit defaults in tool descriptions for smaller models ([6363a89](https://github.com/ernorg/brain/commit/6363a89380dde653067c844a9ba03e25ff7f5f0e))
* **brain-bot:** no markdown formatting, no emojis by default ([ae05dad](https://github.com/ernorg/brain/commit/ae05daddca223dac1f86e211dde7aa40a5b3a60e))
* **brain-bot:** silent ignore for unauthorized users, use Claude for all ([d392ab5](https://github.com/ernorg/brain/commit/d392ab5c198da2378881b235ee43bc33721ccc0e))
* **brain-bot:** simplify system prompt for better multilingual responses ([cd675aa](https://github.com/ernorg/brain/commit/cd675aa76ef7cb01860b0592a408f40a70076b3f))
* **brain-bot:** switch tool model from Gemini to GPT-4o-mini ([dc645e7](https://github.com/ernorg/brain/commit/dc645e71ec8e6d32fa7ca7af5dbf02dc2ac1f846))
* **brain-bot:** tone down personality, answer first then add flavor ([f4181dc](https://github.com/ernorg/brain/commit/f4181dc8d3b38e24af60ee0b932696ddb081d4d2))
* **cms:** add --force-accept-warning flag to skip migration prompt ([cd474d1](https://github.com/ernorg/brain/commit/cd474d1f0923316c992c080046e1e69f7a7290d4))
* **cms:** add missing brain-bot package.json to Dockerfile ([7efa278](https://github.com/ernorg/brain/commit/7efa278aa90820205b86487a2b3dc88d13c9f336))
* **cms:** copy root node_modules for bun symlinks and use bun for migrations ([d1c20fb](https://github.com/ernorg/brain/commit/d1c20fb0dcfa9096c5a99c9288dd2d0ac3c4117a))
* **cms:** copy root tsconfig.json for payload migration (extends ../../tsconfig.json) ([337094f](https://github.com/ernorg/brain/commit/337094f9b4310b0b0bb67c77f62e81aff735260d))
* **cms:** create home directory for nextjs user in Dockerfile ([e71dd71](https://github.com/ernorg/brain/commit/e71dd71408dd4a35ac3fb4eb4e84051a79c6e571))
* **cms:** pipe yes to accept migration prompt in Docker ([f38ac06](https://github.com/ernorg/brain/commit/f38ac06069be8560dee7843d8ba71a88e9b116f1))
* **cms:** set CI=true to skip prompts interactive prompt ([cc877ac](https://github.com/ernorg/brain/commit/cc877acdcfc7df717fe6efa7caddbc58f28d9abc))
* **cms:** use direct payload bin.js path instead of symlink ([e61447f](https://github.com/ernorg/brain/commit/e61447f741bf6a70a00d2541d5c6cc653ba939eb))
* **cms:** use local payload binary and copy tsconfig for migrations ([d8018fa](https://github.com/ernorg/brain/commit/d8018fab9f259166b853c94c62b0dbcaea23c08a))
* **cms:** use node instead of bun for payload migrations (tsx compatibility) ([b32756a](https://github.com/ernorg/brain/commit/b32756a7a1b72cb93624a7da68d23c23e1361f35))
* **cms:** use npx for payload migrations instead of .bin path ([dec0fbe](https://github.com/ernorg/brain/commit/dec0fbe26fa9cc22059f8906840dd039e122cdac))
* **config:** move railway.toml to per-service directories ([01badc5](https://github.com/ernorg/brain/commit/01badc54ca5965eb03d57bca7eaed2e86059be60))

## [1.7.0](https://github.com/ernorg/brain/compare/v1.6.1...v1.7.0) (2026-02-04)


### Features

* **api,brain-bot:** add OpenRouter app attribution for usage tracking ([b1ea280](https://github.com/ernorg/brain/commit/b1ea280e8cb33fa5b3f794ee6929a1be69f96f25))
* **brain-bot:** add custom GitHub tools ([e5b5bfa](https://github.com/ernorg/brain/commit/e5b5bfa03a8c272992e8e86651853eb4a914bab9))
* **brain-bot:** add deployment config for Railway ([bcddfe1](https://github.com/ernorg/brain/commit/bcddfe1f791cb90c17205257a075c6f6615f6c42))
* **brain-bot:** add distinct personality with northern PT dialect ([0e84440](https://github.com/ernorg/brain/commit/0e84440029fbb9f9c3b2f4fc1de7517247a6d53d))
* **brain-bot:** add grammY bot with auth middleware ([b856a55](https://github.com/ernorg/brain/commit/b856a550fccb07858b520c5c5d3718c416971598))
* **brain-bot:** add Mastra agent with MCP integration ([02843e2](https://github.com/ernorg/brain/commit/02843e2ff4a3deb0af1ff1bb29016c4e0e76c731))
* **brain-bot:** scaffold telegram bot app ([1ff346f](https://github.com/ernorg/brain/commit/1ff346fbaadd04477d581914832139fe484ddbaf))


### Bug Fixes

* **api:** add path alias for @/* imports ([79b3733](https://github.com/ernorg/brain/commit/79b3733bd306c7e0c094cfed7f24d6b53aeecec2))
* **brain-bot:** default Linear team to Ern ([b6dc837](https://github.com/ernorg/brain/commit/b6dc837b21ad37f6defc58c2c3583f4140e5168d))
* **brain-bot:** update default OpenRouter model version to 4.5 ([0afa344](https://github.com/ernorg/brain/commit/0afa34479cc1796af7ae55a53f33ba97206a5680))

## [1.6.1](https://github.com/ernorg/brain/compare/v1.6.0...v1.6.1) (2026-02-03)


### Bug Fixes

* **api:** add required maxDuration to trigger.config.ts ([b7f0198](https://github.com/ernorg/brain/commit/b7f01982a539ff9ee75bd40531b5aa423f5de443))
* **api:** update translation model to Opus 4.5 and fix locale mismatch ([16305f2](https://github.com/ernorg/brain/commit/16305f2be92de8decf5fb9739805c14cb5eea1ed))
* **api:** use correct Trigger.dev project ref ([fe07dc2](https://github.com/ernorg/brain/commit/fe07dc2930869e58a88e4e75393f16681e27b3be))
* **api:** use gpt-oss-120b model for translations ([c22f8ab](https://github.com/ernorg/brain/commit/c22f8ab08b1d15e6452a4fa335c043c428083cba))
* **api:** use PORT env var for Railway deployment ([76f0640](https://github.com/ernorg/brain/commit/76f0640e300f5d42504217d2d73183cc4428adbb))

## [1.6.0](https://github.com/ernorg/brain/compare/v1.5.0...v1.6.0) (2026-02-02)


### Features

* **cms:** add initial database migration ([dd8e390](https://github.com/ernorg/brain/commit/dd8e390d2597b7e65e39ff05ae0bd5dd19d54e49))
* **cms:** auto-run migrations on deploy ([7bfdb41](https://github.com/ernorg/brain/commit/7bfdb41dcebb8a28fe2830b8eaf421dadfec4361))
* **marketing:** add Anthropic-style blog frontend ([1c55b71](https://github.com/ernorg/brain/commit/1c55b715b6463002bbc73571871e63733a64f181))


### Bug Fixes

* **cms:** add missing media.prefix column to migration ([66b3019](https://github.com/ernorg/brain/commit/66b30190d943886313b6c1fb4869da22c0b97eec))
* **cms:** enable auto-push for database schema ([549f68c](https://github.com/ernorg/brain/commit/549f68c8db29b0440c19c9e9f4518d94f87c3736))
* **cms:** include S3 client components in import map ([8c64ad3](https://github.com/ernorg/brain/commit/8c64ad33ba2c41ed9e0882c34c21bd2f2ea8dc09))
* **cms:** remove blocks from blog posts, fix legal doc URLs ([ba6436b](https://github.com/ernorg/brain/commit/ba6436b3ed5f9535619d3275b8fcd3d4fb67fa9e))
* **cms:** remove push:true, use committed migrations ([73a280d](https://github.com/ernorg/brain/commit/73a280de5dee9eb23e9bc5c7ceba95396169023f))
* **config:** add @ui/* path alias to app tsconfigs ([62b4e95](https://github.com/ernorg/brain/commit/62b4e955cc183569f352961f7315e753793a115a))
* **ui:** add [@source](https://github.com/source) directives for Tailwind content detection ([4f996ee](https://github.com/ernorg/brain/commit/4f996eefe3d9877df700fdcea470ece6502c05d0))
* **ui:** configure Vercel output directory for Storybook ([2ae4d9e](https://github.com/ernorg/brain/commit/2ae4d9e8beea9c204d21a8d814018f62eb65922d))

## [1.5.0](https://github.com/ernorg/brain/compare/v1.4.0...v1.5.0) (2026-02-01)


### Features

* **cms:** add Railway deployment configuration ([6e429f1](https://github.com/ernorg/brain/commit/6e429f1b99e93c0918e930444a8a4a50ea71f10c))
* **marketing:** add blog/news section with auto-translations ([77188fc](https://github.com/ernorg/brain/commit/77188fc9fec24d00c39c54d8c624d348ef0be549))


### Bug Fixes

* **cms:** add importmap generation to build script ([4886f31](https://github.com/ernorg/brain/commit/4886f3105940801af872be8c9194f017b40399fd))
* **cms:** install Node.js in Docker for Payload CLI ([74236eb](https://github.com/ernorg/brain/commit/74236eb8a0d72602e6592b701152c387a1b2230a))
* **cms:** use ENV instead of cross-env in Dockerfile ([2d1511a](https://github.com/ernorg/brain/commit/2d1511a7aa9c6a6cf9c34710e4eae7684e9910e2))
* **cms:** use node directly for payload CLI in Docker ([f985053](https://github.com/ernorg/brain/commit/f9850536ffe6ada7e49ca79c63c5d3633dbe1e46))
* **cms:** use npx for payload importmap in Docker builds ([47d59c0](https://github.com/ernorg/brain/commit/47d59c096c8418f094b00ba32d0f91a0df2dd23a))

## [1.4.0](https://github.com/ernorg/brain/compare/v1.3.2...v1.4.0) (2026-02-01)


### Features

* **marketing:** add assets, configs, and infrastructure ([c5f5cad](https://github.com/ernorg/brain/commit/c5f5cad5f5d293ecbc408540a77d8be34179dd95))


### Bug Fixes

* **marketing:** address Devin review issues from PR [#22](https://github.com/ernorg/brain/issues/22) ([436aa78](https://github.com/ernorg/brain/commit/436aa788b162c4bfde35a5f0a34f4d1d9967c567))
* **marketing:** move legal routes to root and fix APY chart division by zero ([3619640](https://github.com/ernorg/brain/commit/36196407c64d87b34179fc44ea3c9699f341c78e))
* **ui:** add "use client" directive to context-using components ([77bd446](https://github.com/ernorg/brain/commit/77bd44647014050d0f5649643c83da180478d6e2))

## [1.3.2](https://github.com/ernorg/brain/compare/v1.3.1...v1.3.2) (2026-01-31)


### Bug Fixes

* **release:** add version to PR title pattern for proper release creation ([aa61acf](https://github.com/ernorg/brain/commit/aa61acfced3f9aed67305a9f4e7a46c6bcededb3))
* **release:** switch to simple release-please mode without manifest ([fda48ca](https://github.com/ernorg/brain/commit/fda48caef58c30b543cd5f39f30404a211c1bdf5))

## [1.3.1](https://github.com/ernorg/brain/compare/v1.3.0...v1.3.1) (2026-01-31)


### Bug Fixes

* **release:** simplify release-please config for proper version tagging ([df18a1f](https://github.com/ernorg/brain/commit/df18a1fbc341c0c9aa66e11eee390614a4925abc))

## [1.3.0](https://github.com/ernorg/brain/compare/v1.2.0...v1.3.0) (2026-01-31)


### Features

* **api:** add webhook and job routes with Trigger.dev ([af0c49c](https://github.com/ernorg/brain/commit/af0c49c24bd430862182f024a46e57ef55c4c2f1))
* **cms:** add collections for marketing content ([62c9549](https://github.com/ernorg/brain/commit/62c954909edb5d21c1e6f18fb6d1287f67d4854b))
* **cms:** add content blocks for marketing pages ([2bf2790](https://github.com/ernorg/brain/commit/2bf27901951e697a0f58490fda6e47d18a940d8b))
* **cms:** add header and footer globals ([bc39383](https://github.com/ernorg/brain/commit/bc39383125cdca1e166ae365569db79316bd4343))
* **marketing:** add i18n infrastructure and shared libs ([5d5c6b4](https://github.com/ernorg/brain/commit/5d5c6b4c7ab8e0c0ff3f940e9086a0e2852b389f))
* **marketing:** add marketing pages and routes ([384ebce](https://github.com/ernorg/brain/commit/384ebce239aeb93b0e434bcc64a02c374ee3065a))
* **marketing:** integrate Next.js 16 marketing app into monorepo ([9975d66](https://github.com/ernorg/brain/commit/9975d66a7cc4784e5a21d54fdeb62389b0803b5e))
* **ui:** add noise background component and fonts ([f79d7fb](https://github.com/ernorg/brain/commit/f79d7fb2dc67c013fdeb10ca0482500a478e60dd))


### Bug Fixes

* **api:** add CORS restrictions, security headers, and rate limiting ([8ce2666](https://github.com/ernorg/brain/commit/8ce2666179effa1b70aa2f1c75afb6e6ba319671))
* **api:** preserve HTTPException status codes in catch blocks ([8bc43bf](https://github.com/ernorg/brain/commit/8bc43bfe66a8a4ad6d7aa8a48c57eaeb77b4cde8))
* **marketing:** use timing-safe comparison for revalidate token ([97b32a8](https://github.com/ernorg/brain/commit/97b32a8e69802ab025f216a40b4391659328338f))


### Code Refactoring

* **cms:** simplify collections and reduce block complexity ([a234579](https://github.com/ernorg/brain/commit/a234579c09aa64392199c40c77ba1f64928f08f2))
* **cms:** simplify layout and remove unused styles ([c45b67a](https://github.com/ernorg/brain/commit/c45b67a4282eac152c283ef582e77a5b1d79c869))
* **marketing:** migrate middleware to proxy for Next.js 16 ([fb8c33d](https://github.com/ernorg/brain/commit/fb8c33d45c3e14f6272540a4d39d0efea867b018))

## [1.2.0](https://github.com/ernorg/brain/compare/v1.1.1...v1.2.0) (2026-01-31)


### Features

* **brain:** add branded favicon with Ern logo ([911cb76](https://github.com/ernorg/brain/commit/911cb76631a4e67a9c06407ca11ab9d303f0f71f))
* **cms:** add Payload CMS app aligned with bun monorepo standards ([6570caa](https://github.com/ernorg/brain/commit/6570caaebf18eb3458a0ab15a311ad73dbfe1139))
* **ui:** add argTypes to Storybook stories for interactive controls ([f298514](https://github.com/ernorg/brain/commit/f29851486fe0c98203ed5bb31754f9cc6d5132e9))
* **ui:** switch from shadcn to COSS UI components ([673acad](https://github.com/ernorg/brain/commit/673acadf0d18c60a2f209c29fd4058d4058c33d6))


### Bug Fixes

* **cms:** use port 5004 for E2E tests ([afce205](https://github.com/ernorg/brain/commit/afce205bc34a2f7a122d36b19dd0f28dd60de980))
* **config:** improve release-please to avoid merge conflicts ([272ff64](https://github.com/ernorg/brain/commit/272ff645b491714a6a216753865e44538dda10e7))
* **ui:** correct icon types and add sidebar story ([b99dd32](https://github.com/ernorg/brain/commit/b99dd329d73c7f63795272a9f5f034112b009f9e))
* **ui:** format components and fix direct Tailwind classes ([2bfcc24](https://github.com/ernorg/brain/commit/2bfcc246742d19576f4d711a40b18acb5d6f7018))
* **ui:** restore missing features and update stories for COSS UI ([e6848b7](https://github.com/ernorg/brain/commit/e6848b72de500405a043bee3a3566fe6fda1d4e6))

## [1.1.1](https://github.com/ernorg/brain/compare/v1.1.0...v1.1.1) (2026-01-31)


### Features

* **brain:** add sidebar layout with navigation ([e09e76e](https://github.com/ernorg/brain/commit/e09e76e))
* **ui:** add navigation components for sidebar ([05c0220](https://github.com/ernorg/brain/commit/05c0220))
* **ui:** add reusable Logo component with icon variant ([e98f96e](https://github.com/ernorg/brain/commit/e98f96e))
* **ui:** add argTypes to Storybook stories for interactive controls ([49a06f7](https://github.com/ernorg/brain/commit/49a06f7))
* **ui:** optimize Storybook dependencies for icon packages ([c352a8d](https://github.com/ernorg/brain/commit/c352a8d))


### Bug Fixes

* **ui:** remove DropdownMenuGroup to fix Base UI context error ([d1df1de](https://github.com/ernorg/brain/commit/d1df1de))
* **ui:** rename Brain branding to Ern ([1c10716](https://github.com/ernorg/brain/commit/1c10716))
* **ui:** correct icon types and add sidebar story ([89ec2da](https://github.com/ernorg/brain/commit/89ec2da))

## [1.1.0](https://github.com/ernorg/brain/compare/v1.0.0...v1.1.0) (2026-01-30)


### Features

* **ui:** install shadcn components and organize Storybook ([#2](https://github.com/ernorg/brain/issues/2)) ([59647a2](https://github.com/ernorg/brain/commit/59647a2906a1beeb14b846561109bd319899a282))

## 1.0.0 (2026-01-30)


### Features

* **api:** add API server with Bun.serve ([37b2557](https://github.com/ernorg/brain/commit/37b255791227590ed2504440f885fb463bdda980))
* **shared:** add shared utilities package ([00c9c82](https://github.com/ernorg/brain/commit/00c9c820972be868ea9f7470936dbcc5e5fe6b97))
* **ui:** add storybook stories for all UI components ([3dc95b2](https://github.com/ernorg/brain/commit/3dc95b256385b7f0cebd3cacdbc748f2af239f44))
* **ui:** add UI component library with shadcn and storybook ([a7703b3](https://github.com/ernorg/brain/commit/a7703b319997a47e5dc0e3bcfd7da48d1879dfca))
* **web:** add web app with TanStack Start ([da922e2](https://github.com/ernorg/brain/commit/da922e240fa0ff3d82af4ac7bd63ae0c33471345))


### Bug Fixes

* **ui:** configure Tailwind v4 for Storybook ([ccd0ed8](https://github.com/ernorg/brain/commit/ccd0ed8417968ffc2f5358d9a97f26673e31e4ee))
