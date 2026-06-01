# Changelog

## [1.4.0](https://github.com/ernorg/monorepo/compare/marketing@v1.3.0...marketing@v1.4.0) (2026-04-24)


### Features

* **platform:** link app logo to marketing site URL ([812db79](https://github.com/ernorg/monorepo/commit/812db7951fe2cb67c75a677867c25b77e2c246ca))


### Bug Fixes

* **deps:** bump next to 16.2.4 for aikido advisory ([c2c2365](https://github.com/ernorg/monorepo/commit/c2c2365fd50e0d3fd99b490af3ef82cfe9118f6d))
* **deps:** bump next to 16.2.4 for ERN-650 ([2cd6c2b](https://github.com/ernorg/monorepo/commit/2cd6c2b8b64192f26ce1c712f72125c6a7d67a07))
* **marketing:** apply geo-bypass to yield simulator fetch ([aa719b4](https://github.com/ernorg/monorepo/commit/aa719b486e31d639b6d4f39d70c94ddda0e235cb))
* **marketing:** bypass geo-block Worker and harden i18n fetch ([6574c94](https://github.com/ernorg/monorepo/commit/6574c94f6552f6e2a3bbe2a23007af408378844a))
* **marketing:** bypass geo-block Worker and harden i18n fetch ([31ab9c8](https://github.com/ernorg/monorepo/commit/31ab9c8ba5b241dc71b8b6a6483c8ddcc2452888))
* **marketing:** strip trailing slash from PLATFORM_URL when fetching translations ([5b49db6](https://github.com/ernorg/monorepo/commit/5b49db6276f29327ed1258adc3aa36ee07bf0757))

## [1.3.0](https://github.com/ernorg/monorepo/compare/marketing@v1.2.0...marketing@v1.3.0) (2026-04-06)


### Features

* **marketing:** refresh share-and-earn layout and dynamic yield simulator ([#177](https://github.com/ernorg/monorepo/issues/177)) ([8a89d50](https://github.com/ernorg/monorepo/commit/8a89d50fe8fa53e11ccac6991f5a862740040ec6))


### Bug Fixes

* **marketing:** dynamic fetch for yield simulator API ([#479](https://github.com/ernorg/monorepo/issues/479)) ([a7c30be](https://github.com/ernorg/monorepo/commit/a7c30be921d42e78bcf55f6c174f9ff5502b96ed))

## [1.2.0](https://github.com/ernorg/monorepo/compare/marketing@v1.1.0...marketing@v1.2.0) (2026-03-23)


### Features

* **config:** migrate from dotenvx to Doppler ([#273](https://github.com/ernorg/monorepo/issues/273)) ([908f86a](https://github.com/ernorg/monorepo/commit/908f86aa9ef1e7ef530f6ad20aeb3097605a8e1d))

## [1.1.0](https://github.com/ernorg/monorepo/compare/marketing@v1.0.0...marketing@v1.1.0) (2026-03-18)


### Features

* **marketing:** proxy PostHog requests through /ingest to bypass ad blockers ([d9daad9](https://github.com/ernorg/monorepo/commit/d9daad92da9d4dd58b6e7c2ad9f4187c387ea9fe))


### Bug Fixes

* **config:** extract vercel ignoreCommand to script ([dd69662](https://github.com/ernorg/monorepo/commit/dd69662468316f0f8fd9764ae02464181cf7c7d4))
* **config:** extract vercel ignoreCommand to script ([347b4bc](https://github.com/ernorg/monorepo/commit/347b4bcb0e83bb91b138f186c207afe9c24c6140))
* **config:** ignore platform changes in vercel builds ([6d71c76](https://github.com/ernorg/monorepo/commit/6d71c764c4120eaa0b523d16662f983d76c32aa5))
* **config:** ignore platform changes in vercel builds ([f00578f](https://github.com/ernorg/monorepo/commit/f00578fa84dc2f21c27f399e03d1f0fa6baf0ef8))
* **config:** scope vercel turbo-ignore commands ([a25e53f](https://github.com/ernorg/monorepo/commit/a25e53fd422ee09aa78fa1363c738961e0c9662b))
* **config:** scope vercel turbo-ignore commands ([f7c4799](https://github.com/ernorg/monorepo/commit/f7c47998ee92bdf011d5faa36c810914f7a4dba3))
* **config:** update OG description ([6efd58d](https://github.com/ernorg/monorepo/commit/6efd58d28df96ea7707ff427204e372a5c5e9f75))
* **config:** update OG description ([3a106d8](https://github.com/ernorg/monorepo/commit/3a106d83d634332ba8d533001c6cb65e766cbd9b))
* **docs:** update audit links and add Holborn auditor ([6c0f8ac](https://github.com/ernorg/monorepo/commit/6c0f8acd3f525ece63c56aa0870b6815f0904406))
* **docs:** update audit links and add Holborn auditor ([f31c061](https://github.com/ernorg/monorepo/commit/f31c061a75816b05f7e8154f106abc8e01c0a1ab))
* **marketing,platform:** address Devin review and CI security audit ([9eab94b](https://github.com/ernorg/monorepo/commit/9eab94bedf618a8c44cd3efae86ccadd9df8d42b))
* **marketing,platform:** use US PostHog instance instead of EU ([069b1b6](https://github.com/ernorg/monorepo/commit/069b1b64939b716ef6e289ba9a8932fb943fa957))
* **marketing:** expose cms url for client media paths ([b9bdd53](https://github.com/ernorg/monorepo/commit/b9bdd532143055d8402f8820f8c353ceb258b0be))
* **marketing:** expose og images to crawlers ([c321226](https://github.com/ernorg/monorepo/commit/c321226d4e4a887d60fe1d43dffc242994c1e08a))
* **marketing:** fix news page empty state and add News link to footer ([2b19679](https://github.com/ernorg/monorepo/commit/2b196795284794cbbdee8ec710c25e6bef079540))
* **marketing:** fix og image metadata for crawlers ([221e3eb](https://github.com/ernorg/monorepo/commit/221e3ebbb9574fdf27632a84be4067f171f0091f))
* **marketing:** isolate client-safe media url resolver ([cc7381e](https://github.com/ernorg/monorepo/commit/cc7381e940271e539a4592f91a5c3457c38c6783))
* **marketing:** resolve blog rich-text image URLs ([5d5b6c9](https://github.com/ernorg/monorepo/commit/5d5b6c96ae81a99d6c1a2a749cb8320661225673))
* **marketing:** resolve blog rich-text image URLs ([b9a5eb3](https://github.com/ernorg/monorepo/commit/b9a5eb3ed91842b6d36b693b6807fad786d86cf7))
* **marketing:** resolve production metadata domain ([c2a9610](https://github.com/ernorg/monorepo/commit/c2a9610adb87200d577b42da7c09d5214e60ab5a))
* **marketing:** simplify site url resolution ([12122ed](https://github.com/ernorg/monorepo/commit/12122ed16e44466fbe9eea8de6a7f420fe760d41))
* **platform:** Fix Halborn typo ([51983d7](https://github.com/ernorg/monorepo/commit/51983d7ccb016a7959a8c18357772cb28b5607f9))
* **platform:** resolve merge conflicts with main (rebalance lib + emergency shutdown) ([32aadcd](https://github.com/ernorg/monorepo/commit/32aadcdd063fdb9cb56382da091413bb771a2390))
