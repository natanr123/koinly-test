# Work Log

## Context
- Reviewing `Backend task (CSV mappers).pdf` and `README.md` confirms goal: build CoinSmart and CoinMetro CSV mappers using existing mapper DSL and validate via RSpec snapshots.

## Insights
- CoinSmart CSV records deposits, withdrawals, and trades across separate ledger rows keyed by timestamp and reference type; trades bundle credit (asset in), debit (asset out), and fee lines.
- CoinMetro exports share headers; `coinmetro-xcm.csv` logs paired `Order` rows per trade (asset and fiat legs) while `coinmetro-qnt.csv` condenses each order to a single row using `Other Amount` for the counter currency. Deposits carry explicit `Fees` in the same currency.

## Open Questions
- Confirm whether CoinSmart fee rows should be treated as separate withdrawal legs or as trade fees when aggregating; snapshots will validate.
- Determine if CoinMetro trade `Amount` values are net of fees or gross; plan to treat `Amount` as gross and rely on explicit fee column, adjusting if dumps show double-counting.

## Next Steps
- Design mapper transformations: group CoinSmart rows by timestamp/reference, derive trade/deposit/withdraw payloads, and handle CoinMetro orders by grouping on description.
- Implement mappers, wire snapshots in specs, run focused RSpec suites with `DUMP=1` for reconciliation, and regenerate snapshots when outputs stabilize.

## Design Notes
- CoinSmart plan: iterate ledger rows (excluding summary totals), bucket by `[Time Stamp, Reference Type]`, and emit combined transactions per bucket—trade buckets capture credit/debit legs plus fee lines; withdraw buckets combine outbound amount with associated fee, while deposits map directly.
- CoinMetro plan: group rows on normalized `Description`; `Order` groups emit trades using primary row for amount/fee and `Other Amount` for the counterparty leg (fallback to companion rows when present); `Deposit` groups create deposits with optional fee deductions.

## Progress
- Implemented `CoinsmartMapper` with grouping by reference type, conversion helpers for trade/deposit/withdraw buckets, and `Time.strptime` based timestamp parsing.
- Implemented `CoinmetroMapper` supporting dual-format order rows, deposit handling, and generic fallback for any unmatched descriptions while normalizing fee data.
- Refined CoinSmart trade handling to iterate chronologically, pairing legs and fees sequentially to tolerate millisecond offsets between isomorphic ledger entries.

## Challenges
- CoinSmart withdraw fees were recorded seconds after the primary ledger line, so simple timestamp grouping failed; resolved by sequential grouping per reference type.
- CoinSmart executed multiple trades within the same second, requiring smarter bucketing to avoid merging distinct conversions; handled by finalizing trade groups only after both legs are present and a new trade begins.
