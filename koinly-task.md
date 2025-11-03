# Backend Task: CSV Mappers

## Overview

This is a backend coding task for building CSV mappers for a cryptocurrency portfolio tracking application (Koinly). The system calculates account balances by importing transaction lists from various crypto exchanges that provide data in different CSV formats.

## Concept

Think of this as a "portfolio" tracking application for cryptocurrencies. A portfolio is the total value across all accounts - similar to how you might have $2,000 in Swiss bank and $10,000 in Bank of America for a total portfolio of $12,000.

### Transaction Types

1. **Deposits** - Adding money to an account
2. **Withdrawals** - Removing money from an account
3. **Trades** - Converting one asset into another (unique to crypto)

### Example Flow

```
- Deposit $150,000 in Swiss bank
- Withdraw $140,000 from Swiss bank
- Withdraw $8,000 from Swiss bank
- Final balance = 150,000 - 140,000 - 8,000 = $2,000

- Convert 1,500 USD into 1,200 GBP
- Final balance = 500 USD and 1,200 GBP
```

## Data Mapping

Transactions are mapped to the system using a `mapped_row` object with these fields:

### For Deposits:
```ruby
to_amount: 150000
to_currency: "USD"
```

### For Withdrawals:
```ruby
from_amount: 140000
from_currency: "USD"
```

### For Trades:
```ruby
from_amount: 1500
from_currency: "USD"
to_amount: 1200
to_currency: "GBP"
```

### Alternative Syntax:
You can also use `amount` and `currency` fields:
- `amount: 150000` (positive) → converted to `to_amount`
- `amount: -140000` (negative) → converted to `from_amount`

The `BaseMapper` class handles this conversion based on the sign.

**Required Field**: All transactions must have a `date` field.

## The Task

### Objective
Create two mappers:
1. **CoinSmart Mapper** - handles CoinSmart.csv
2. **CoinMetro Mapper** - handles both coinmetro-xcm.csv and coinmetro-qnt.csv

### CSV Files to Download
- CoinSmart.csv (1.4 KB)
- coinmetro-xcm.csv (9.3 KB)
- coinmetro-qnt.csv (9.1 KB)

### Time Expectation
- Most candidates complete in 3-5 hours
- Requiring 10+ hours usually indicates a role mismatch
- Don't over-invest time - if it takes too long, it may not be the right fit

### Time Allocation Recommendation
- **75%** - Understanding CSV structure (deposits, withdrawals, trades)
- **25%** - Writing code

## Guidelines

1. **Avoid refactoring** `BaseMapper` (it's intentionally large)
2. **Production-ready code** - solve as if going to production
3. **Less code is better** - keep it simple and clean
4. **Use the DSL extensively** - look at examples and utilize it fully
5. **Understand transaction flow** - this is critical for success

## Critical Success Factors

### Understanding Transaction Structure

The **trickiest part** that causes most candidates to fail is deeply understanding the transaction structure in CSV files. It's not always as simple as it looks at first glance.

**Tips for identifying transactions:**
- Negative amounts (e.g., -140000) → likely a withdrawal
- Transaction with 2 currencies → possibly a trade
- Balance column → verify final balance matches first/last row
- Deposit + withdrawal at same time → likely a trade (2 separate rows)

### Debugging and Validation

- Run tests with `DEBUG=1` flag to see detailed output
- **Pay attention to snapshots** and debug files
- **Don't only rely on snapshot output** - also examine how transactions are mapped
- Verify balances match expectations

## Expectations

### Data Quality
- **Input data may not be correct** - this is reality at Koinly
- Dig into the data and understand it thoroughly
- Spot anomalies and ensure clean output
- Handle real-world data issues

### Skills Being Tested
- Problem-solving in limited context environments
- Working with 3rd party data without extensive documentation
- **Debugging ability**
- **Attention to detail**
- This reflects real-life scenarios at Koinly

### Code Quality
- Production-ready code and data
- Clean, maintainable implementation
- Extensive use of provided DSL

## Submission

When complete:
1. Create a pull request
2. Explain your thought process
3. Share the link

Good luck!