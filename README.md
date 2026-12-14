# Collateral-Backed Stablecoin (DSC Study)

Assignment 18 | Solidity 0.8.24 | Foundry

## Objective
Deposit collateral, use a price feed, mint a dollar-targeting stablecoin, observe falling health factor and liquidate an unsafe position.

## Project layout
- `src/Assignment.sol` — implementation
- `test/Assignment.t.sol` — local Foundry tests
- `script/Deploy.s.sol` — deployment entry point
- `setup.sh` — pinned library installation
- `.github/workflows/ci.yml` — build/test workflow

## Getting started
Install Foundry from https://getfoundry.sh/introduction/installation/ and Git. From this repository:

```bash
bash setup.sh
forge build
forge test -vvv
```

## Deploy
Start `anvil` in a separate terminal. Import a dedicated test-only signer with `cast wallet import test-deployer --interactive` (never commit keys). Set any variables documented below; use `cp .env.example .env`, edit, then `set -a; source .env; set +a`.

```bash
forge script script/Deploy.s.sol:Deploy --rpc-url http://127.0.0.1:8545 --account test-deployer --sender YOUR_SIGNER_ADDRESS --broadcast
```

Replace the RPC URL with a configured testnet URL for live testing. Fund the signer with test ETH. Do not use mainnet or real funds.

## Demonstration and design notes
Inspired by Patrick Collins' educational DSC project; this is an independently written, single-collateral learning variant, not the original code. Collateral must have 18 decimals, the oracle must quote USD and have at most 18 decimals. Debt and stablecoin use 18 decimals. A 50% liquidation threshold means minimum 200% collateralization at mint. Health factor = (collateral USD * 50%) / debt; below 1 permits liquidation. Liquidation gives a 10% collateral bonus, but requires health improvement. Deep insolvency can prevent liquidation; no bad debt resolution, peg stabilization, L2 sequencer uptime checks, governance, or audit is provided. Do not use real funds. Local mocks are intentionally permissionless and not real price feeds. For testnet configure a compatible 18-decimal WETH and a fresh ETH/USD Chainlink feed, choose an appropriate staleness limit for its heartbeat, and obtain test WETH separately. On L2 add sequencer uptime/grace checks before considering any production design.

References: https://github.com/Cyfrin/foundry-defi-stablecoin-cu and https://docs.chain.link/data-feeds.

Example test: $2,000 collateral, $800 debt => HF 1.25. At $1,400 collateral, HF 0.875. A liquidator repays $200 debt and seizes about $220 collateral; the remaining position improves.

## Verification status
Educational starter project. Source and tests supplied; not independently compiled or executed in the generation environment. Run the commands above and record actual output before claiming passing tests or deployed addresses. Not audited or production-ready.
