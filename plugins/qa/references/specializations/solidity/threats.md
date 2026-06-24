# Solidity Threat Profiles (specialization)

Instantiates the generic `references/threat-taxonomy.md` schema for Solidity.
Loaded **only** on Solidity reviews (via `agents/references/solidity.md`). The
usage contract from the generic taxonomy applies here too: **identify, then
translate into targets — never paste this prose into `.qa/targets.md`.**

Same 5-field schema: **Detection signals → Ranked adversaries → Attack patterns → Critical invariants → Look first.**

## Protocol-type profiles

### Lending / borrowing
- **Detection signals** — collateral, borrow, repay, liquidate, health factor, interest accrual.
- **Ranked adversaries** — self-liquidation arbitrageur > oracle manipulator > bad-debt griefer.
- **Attack patterns** — liquidation leaves bad debt, health-factor rounding, interest accrual drift, borrow against manipulated collateral price.
- **Critical invariants** — protocol never insolvent; a position can always be liquidated before it goes underwater; debt ≤ collateral value.
- **Look first** — liquidation math and the collateral-price source it trusts.

### AMM / DEX
- **Detection signals** — swap, addLiquidity, removeLiquidity, reserves, `k` invariant, LP shares, hooks/callbacks, auto-rebalance / reposition, fulfilment via an external router.
- **Ranked adversaries** — sandwich/MEV bot > flash-loan / JIT-liquidity price mover > auction-won fee manager > first LP.
- **Attack patterns** — missing slippage/deadline, reserve manipulation, fee rounding, first-LP share inflation; **JIT / flash liquidity** sizing a threshold-triggered action then unwinding; **caller-supplied hooks** replayed or selectively run by a trusted router (the order signature is not hook authorization); a **fee/price-setting manager** holding a price manipulation in place by suppressing the corrective arbitrage.
- **Critical invariants** — the **full math family** (see `agents/references/solidity.md` → "Invariant families for math / accounting"): conservation (`x*y≥k` after fees, no swap mints value), reversibility (a round-trip leaves the actor no better off), parity (exact-in ≡ exact-out, quoter ≡ swap, curve cumulative ≡ inverse), liveness (no reachable state reverts a core op), monotonicity, boundedness; LP shares track pool value; rounding favors the protocol on every branch.
- **Look first** — the swap/curve math (the whole invariant family, not just value-mint), reserve-update ordering vs external transfers, and any hook/router/auto-action seam where caller-supplied calls or transient liquidity enter.

### Vault / yield (ERC-4626-like)
- **Detection signals** — deposit, withdraw, `totalAssets`, `convertToShares`/`Assets`, share price.
- **Ranked adversaries** — first-depositor inflation attacker > donation griefer.
- **Attack patterns** — first-depositor share inflation, donation skews share price, rounding favors attacker on withdraw.
- **Critical invariants** — shares↔assets conversion is monotonic and rounds toward the protocol; empty-vault edge is safe.
- **Look first** — the share-price formula at zero/near-zero supply.

### Stablecoin
- **Detection signals** — peg, mint/redeem, collateral ratio, stability fee, price band.
- **Ranked adversaries** — depeg arbitrageur > collateral-price manipulator.
- **Attack patterns** — mint/redeem asymmetry breaks peg, collateral valuation gamed, fee/rebase rounding.
- **Critical invariants** — every minted unit is backed; mint and redeem are value-symmetric; peg defenses can't be drained.
- **Look first** — the mint and redeem paths side by side for asymmetry.

### Perps / derivatives
- **Detection signals** — position, margin, funding rate, leverage, mark/index price, PnL.
- **Ranked adversaries** — funding-rate gamer > mark-price manipulator > liquidation front-runner.
- **Attack patterns** — mark-price manipulation, funding accrual rounding, liquidation ordering, PnL socialization gaps.
- **Critical invariants** — sum of PnL is zero-sum vs the pool; margin always covers worst-case; mark price is manipulation-resistant.
- **Look first** — mark-price source and the liquidation trigger that consumes it.

### Liquid staking (LST)
- **Detection signals** — stake, unstake, exchange rate, rewards, validator set, withdrawal queue.
- **Ranked adversaries** — exchange-rate manipulator > withdrawal-queue jumper.
- **Attack patterns** — rate manipulation on deposit/withdraw, reward accounting drift, queue ordering abuse, slashing socialization.
- **Critical invariants** — exchange rate reflects real backing; rewards/slashing distribute fairly; queue is FIFO/fair.
- **Look first** — the exchange-rate update and what external value it reads.

### Bridge / cross-chain
- **Detection signals** — lock/mint, burn/release, message verification, relayer, merkle proof, nonce.
- **Ranked adversaries** — forged-message attacker > replayer > relayer collusion.
- **Attack patterns** — proof/signature forgery, replay across chains, mint without lock, message-ordering gaps.
- **Critical invariants** — locked supply == minted supply across chains; every message verified and consumed once.
- **Look first** — the message-verification and replay-protection logic on the mint side.

### Governance
- **Detection signals** — propose, vote, queue, execute, timelock, voting power, quorum.
- **Ranked adversaries** — flash-loan voter > proposal smuggler > timelock bypasser.
- **Attack patterns** — flash-loan vote-buying, snapshot timing, malicious proposal payload, timelock/quorum bypass.
- **Critical invariants** — voting power is snapshot-bound and not flash-borrowable; only passed proposals execute, after the timelock.
- **Look first** — how voting power is measured and at which block.

## Temporal phases (Solidity)

- **Deploy / init** — uninitialized proxies, `initialize` front-running, constructor vs initializer state, default-zero admin.
- **Steady-state** — the profile patterns above under live MEV and concurrency.
- **Upgrade** — storage-collision in UUPS/transparent proxies, gap variables, un-migrated state, new logic breaking old invariants.
- **Shutdown** — pausable weaponized to freeze withdrawals, emergency-withdraw skipping accounting.

## Token-assumption matrix

For every external token the protocol touches, ask which assumption it violates and trace the consequence into accounting. Each row is a candidate target ("trace `<assumption>` through `<flow>`").

| Token behavior | Breaks the assumption that… | Where it bites |
|----------------|------------------------------|----------------|
| Fee-on-transfer | received amount == sent amount | deposit/transfer accounting credits too much |
| Rebasing | balance is stable between reads | cached balances, share math, accounting drift |
| USDT-style (no return / returns false) | `transfer` returns bool / reverts on fail | unchecked return → silent failure, phantom credit |
| ERC-777 | `transfer` has no external callback | reentrancy via `tokensReceived`/`tokensToSend` hooks |
| Non-18 decimals | every token is 18 decimals | scale mismatch, precision loss, mispriced amounts |
| Blacklist / freeze | transfers always succeed for valid balances | a frozen recipient bricks a flow; stuck funds |
| Pausable | the token is always transferable | a paused token freezes dependent protocol flows |
| Upgradeable | token semantics are fixed | a future token upgrade can change behavior under you |
