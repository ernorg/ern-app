# Contracts V2

## Halmos (symbolic execution)

[Halmos](https://github.com/a16z/halmos) symbolically verifies properties in `test/halmos/` for all inputs within the specified assumptions/bounds — not just random samples like fuzz testing.

### What's verified

- **Share math** (`HalmosShareMath`): ERC4626 round-trip safety, monotonicity, rounding direction, virtual shares protection
- **Access control** (`HalmosAccessControl`): Provider `onlyVault` modifier for all callers, deposit/withdraw/harvest accounting invariants
- **Reward streaming** (`HalmosRewardStreaming`): `rewardPerToken` monotonicity, `earned` monotonicity, reward conservation, proportional distribution
- **Vault emergency** (`HalmosVault`): `pauseProvider`/`unpauseProvider`/`emergencyExitProvider` access control, pause allocation conservation, HodlProvider protection, status transition guards

### Running locally

```bash
pip install halmos

cd apps/platform/contracts/v2

# Run all symbolic tests
halmos

# Run a specific contract
halmos --match-contract HalmosShareMath

# Run a single check
halmos --match-contract HalmosAccessControl --function check_onlyVaultCanDeposit
```

Config is in `halmos.toml`. Some checks with complex math (e.g. `Math.mulDiv` with 3+ symbolic params) may take several minutes or require increased solver timeouts:

```bash
halmos --solver-timeout-assertion 600000
```
