# My Solution Process - CSV Mappers Task

## Initial Understanding

When I first read the task, I was a bit overwhelmed. The PDF said most candidates complete it in 3-5 hours, and that spending more than 10+ hours usually indicates a mismatch with the role. That put some pressure on me, but I decided to follow their advice: spend 75% of time understanding the data, and only 25% writing code.

The core concept was clear enough - I need to map transactions from CSV files into a system that tracks cryptocurrency portfolios. The tricky part? Figuring out what's a deposit, what's a withdrawal, and what's a trade just by looking at the CSV structure.

## Step 1: Examining the CSV Files

### CoinSmart.csv

I opened this file first and immediately noticed something interesting:

```
,Credit,Debit,Transaction Type,Reference Type,Product,Balance,Time Stamp
,,0.3,Fee,Withdraw,ADA,2.98e-09,2019/11/19 13:43:08.145
,,12194.35725262,Other,Withdraw,ADA,0.30000000298,2019/11/19 13:42:55.873
,6068.14771351,,Trade,Trade,ADA,12194.65725262300,2019/11/18 12:24:47.891
,,12.13629542702,Fee,Trade,ADA,6126.50953911298,2019/11/18 12:24:47.890
,,360.10815791053700,Trade,Trade,CAD,0.00151270282256,2019/11/18 12:24:47.890
```

**My observations:**
- Credit = incoming (like receiving coins)
- Debit = outgoing (like sending coins)
- There are separate rows for fees in trades!
- The Balance column shows running balance
- At the bottom, there are "Total" rows that I'd need to skip

**The first challenge:** Understanding how trades work here.

I started by looking at the Balance column to understand the flow:
- Row with Balance `12194.65725262300` → receiving 6068 ADA (timestamp: .891)
- Next row Balance `6126.50953911298` → losing 12.13 ADA (fee) (timestamp: .890)
- Next row Balance `0.00151270282256` → this is CAD! Sending 360.10 CAD (timestamp: .890)

Wait, these are all related! Looking at the timestamps: `2019/11/18 12:24:47` - they all happen within the same second (milliseconds .890 and .891). They're practically simultaneous!

Then I looked at the columns more carefully:
1. Row 1: Credit = 6068 ADA, `Transaction Type = Trade`, `Reference Type = Trade`, Time: .891
2. Row 2: Debit = 12.13 ADA, `Transaction Type = Fee`, `Reference Type = Trade`, Time: .890
3. Row 3: Debit = 360.10 CAD, `Transaction Type = Trade`, `Reference Type = Trade`, Time: .890

**My realization:** A single trade is split across 3 separate CSV rows!
- All have `Reference Type = Trade` (this is the key identifier!)
- All happen within the same second (milliseconds differ by only 1ms - .890 vs .891)
- One has Credit (what you receive)
- One has Debit + Transaction Type = Fee (the trading fee)
- One has Debit (what you send)

This meant I needed to:
1. Identify rows that belong together (within 1 second of each other + Reference Type = Trade)
2. Group them into a single trade transaction
3. Make sure the fee row is recognized as a fee, not a separate withdrawal

This also explained why I needed `by_date: 1` - it groups transactions within 1 second. If I used exact timestamp matching, it would fail because of the millisecond differences!

### CoinMetro files

Looking at coinmetro-xcm.csv:
```
Currency,Date,Description,Amount,Fees,Price,Pair,Other Currency,Other Amount
EUR,2019-08-05 10:17:04.163 ,Order 9299c57368fb4f00,-1494.4,0.00,0.0410009,XCM/EUR,XCM,36448.0
XCM,2019-08-05 10:17:04.162 ,Order 9299c57368fb4f00,36461.567962500005,-13.7,0.0410010,XCM/EUR,EUR,-1494.96
```

**My realization:** This is even more complex! Each trade has TWO rows - one for each currency. The Amount can be positive or negative. The Fees are already in the data. And the "Other Currency" and "Other Amount" tell you what you're trading for.

Then I looked at coinmetro-qnt.csv:
```
QNT,2020-04-03 12:28:10.361 ,Order fca2ff7581dea1ef,1.8662319,0.00187,4.65179,QNT/EUR,EUR,-8.68
```

**The pattern I noticed:** Same format, but this file only has QNT trades. Both files have the same headers, which means one mapper should handle both!

## Step 2: Understanding the Codebase

This was the hardest part. I had to learn how the mapping system works without refactoring BaseMapper (as instructed).

### Studying DefaultMapper

I opened `default_mapper.rb` and saw this structure:

```ruby
mappings [
  {
    id: 'sample',
    required_headers: ['date', 'sent amount', ...],
    header_mappings: {
      date: 'date',
      from_amount: 'sent amount',
      ...
    },
    process: ->(mapped, raw, _) do
      # custom logic here
    end
  }
]
```

**Key learnings:**
- `required_headers` - used to match CSV files to the right mapper
- `header_mappings` - simple column mapping
- `process` - lambda where you can add custom logic
- Fields like `from_amount`, `to_amount`, `from_currency`, `to_currency` for trades
- Or just `amount` and `currency` for deposits/withdrawals (sign-based)

### Studying AbraMapper and AnxproMapper

The AbraMapper taught me about grouping:

```ruby
group: {
  by_hash: ->(mapped, row) { row['Transaction ID'] },
  eligible: ->(mapped, row) { row['Transaction type'].match(/Buy|Sell/) },
}
```

This groups rows by transaction ID! That's exactly what I needed for CoinSmart.

The AnxproMapper showed me that you can override `fetch_rows` to do custom processing. But I wanted to keep it simple and use the DSL.

## Step 3: First Attempt - CoinSmart Mapper

### Initial Implementation

I started with this logic:

```ruby
if raw['Credit'].present?
  mapped[:to_amount] = raw['Credit']
  mapped[:to_currency] = raw['Product']
end

if raw['Debit'].present?
  if raw['Transaction Type'] == 'Fee'
    mapped[:fee_amount] = raw['Debit']
    mapped[:fee_currency] = raw['Product']
  else
    mapped[:from_amount] = raw['Debit']
    mapped[:from_currency] = raw['Product']
  end
end
```

Added grouping:
```ruby
group: {
  by_date: 1,  # group within 1 second
  eligible: ->(mapped, row) { row['Reference Type'] == 'Trade' },
}
```

**My grouping logic:**
1. Mark only rows with `Reference Type == 'Trade'` as eligible for grouping (deposits/withdrawals shouldn't be grouped)
2. Group eligible rows if they occur within 1 second of each other (the `by_date: 1` parameter)
3. In the process block, map each row type differently:
   - Credit row → `to_amount`, `to_currency` (what you're receiving)
   - Debit row → `from_amount`, `from_currency` (what you're sending)
   - Fee row → `from_amount`, `from_currency`, `label: Txn::COST` (the fee)

Then BaseMapper's `resolve_groups` method automatically merges these 3 rows into a single trade transaction with the fee attached. I learned this by reading the BaseMapper source code around line 520.

### First Test Failure!

When I ran the test:
```
error_count: 7
```

**The problem:** Fee rows had NO from_currency or to_currency set, causing "both sent currency (from) and received currency (to) are blank" errors.

**My debugging process:**
1. Read the snapshot to see what failed
2. Noticed fee rows were being processed as separate transactions
3. Realized I needed to mark them differently for grouping

### The Fix

I looked at BaseMapper's `resolve_groups` method and found this:

```ruby
fee = group.select { |x| x[:label] == Txn::COST }
```

Aha! Fee transactions need `label: Txn::COST` to be grouped properly!

Changed my code:
```ruby
if raw['Transaction Type'] == 'Fee'
  if raw['Reference Type'] == 'Trade'
    # Trade fee - mark for grouping
    mapped[:from_amount] = raw['Debit']
    mapped[:from_currency] = raw['Product']
    mapped[:label] = Txn::COST
  else
    # Withdrawal fee
    mapped[:amount] = -raw['Debit'].clean_d
  end
end
```

**Result:** Tests passed! Balances were correct! 9 transactions, 0 errors.

### Refactoring for Clarity

After getting it working, I took a step back and looked at my code. I had nested if statements checking Credit/Debit first, then Reference Type. But when I looked at the CSV more carefully, I realized **Reference Type is the primary classifier**:

- Deposit
- Withdraw
- Trade

**My initial approach:**
```ruby
if Credit.present?
  if Reference Type == 'Trade'
    # ...
  else
    # ...
  end
end
if Debit.present?
  if Transaction Type == 'Fee'
    if Reference Type == 'Trade'
      # ...
```

This was hard to follow!

**Better approach - case statement on Reference Type:**
```ruby
case raw['Reference Type']
when 'Deposit'
  mapped[:amount] = raw['Credit']

when 'Withdraw'
  mapped[:amount] = -raw['Debit'].clean_d

when 'Trade'
  if raw['Credit'].present?
    # Receiving side
    mapped[:to_amount] = raw['Credit']
    mapped[:to_currency] = raw['Product']
  elsif raw['Debit'].present?
    if raw['Transaction Type'] == 'Fee'
      # Trade fee
      mapped[:label] = Txn::COST
    end
    mapped[:from_amount] = raw['Debit']
    mapped[:from_currency] = raw['Product']
  end
end
```

**Why this is better:**
- Structure matches the business logic (3 transaction types)
- Easier to read - each case is isolated
- Each branch is clear about what it handles
- Still handles all the edge cases (fees, Credit/Debit)

This reminded me of the 75/25 rule - understanding the data structure led to cleaner code!

## Step 4: CoinMetro Mapper - The Duplicate Row Problem

### Initial Approach

I started simple:

```ruby
if raw['Description']&.match(/Order/)
  # It's a trade
  mapped[:to_amount] = raw['Amount'] if raw['Amount'].clean_d > 0
  mapped[:to_currency] = raw['Currency']
  mapped[:from_amount] = raw['Other Amount'].abs
  mapped[:from_currency] = raw['Other Currency']
end
```

### The Challenge

When I ran the test on coinmetro-xcm.csv, I got way too many transactions! The problem:

Each trade has TWO rows:
- EUR row: Amount = -1494.4 (negative), Other Amount = 36448.0 (positive)
- XCM row: Amount = 36461.57 (positive), Other Amount = -1494.96 (negative)

If I process both, I'm creating duplicate trades!

### The Solution

I needed to detect which row to use:

```ruby
if amount > 0
  # This is the "receiving" side - use this one
  mapped[:to_amount] = amount
  mapped[:to_currency] = raw['Currency']
  mapped[:from_amount] = other_amount.abs
  mapped[:from_currency] = raw['Other Currency']
else
  # This is the "sending" side - skip if other side is positive
  mapped[:skip] = true if other_amount > 0

  # But if other_amount is also negative (qnt file), use this row
  if other_amount < 0
    mapped[:from_amount] = amount.abs
    mapped[:from_currency] = raw['Currency']
    mapped[:to_amount] = other_amount.abs
    mapped[:to_currency] = raw['Other Currency']
  end
end
```

**The logic:**
- Always use the row where Amount is positive (the "buy" side)
- Skip the negative Amount row if it has a corresponding positive row
- But in the QNT file, both rows have specific patterns, so handle that too

### Fee Handling

Fees were straightforward once I understood they're already separate in the Amount column:

```ruby
fees = raw['Fees'].clean_d.abs
if fees > 0
  mapped[:fee_amount] = fees
  mapped[:fee_currency] = raw['Currency']
end
```

### Deposit Handling

CoinMetro has deposit rows with fees:

```
EUR,2019-08-02 14:21:53.521 ,Deposit 5d4446d26a4e9d27133fe37b - completed,8980,20.0
```

The fee (20.0) creates a separate withdrawal transaction automatically due to BaseMapper's fee handling logic.

## Step 5: Testing and Validation

### Test Results

**CoinSmart:**
- ✅ 9 transactions
- ✅ 0 errors
- ✅ Balances: BTC: 0.00000001, CAD: 0.0015127, ADA: ~0
- ✅ Fees properly grouped with trades

**CoinMetro XCM:**
- ✅ 53 transactions
- ✅ 46 rows skipped (the duplicate negative rows!)
- ✅ 0 errors
- ✅ Deposits, buys, sells, and TGE all working

**CoinMetro QNT:**
- ✅ 94 transactions
- ✅ 0 skipped (single row per trade)
- ✅ 0 errors
- ✅ All trades mapped correctly

### Using DUMP=1

I ran `DUMP=1 bundle exec rspec` to see the detailed output. The balance calculations in the dump files confirmed everything was correct:

**CAD.csv:**
```
date,amount,balance
2019-10-06 09:01:55 UTC,97.5,97.5
2019-10-13 00:35:02 UTC,-97.3684872975,0.1315127025
```

Perfect! The balance progression matched my expectations.

## Challenges and How I Overcame Them

### Challenge 1: Understanding Grouping

**Problem:** Didn't understand how `resolve_groups` works in BaseMapper.

**Solution:** Read the BaseMapper code carefully. Found that fees need `label: Txn::COST` to be recognized and grouped properly with their trades.

### Challenge 2: Duplicate Rows in CoinMetro

**Problem:** Processing both sides of a trade created duplicates.

**Solution:** Used logic to detect which row to process based on the sign of Amount and Other Amount. Skip one row when both exist, but handle single-row case too.

### Challenge 3: Unknown Attribute Error

**Problem:** Got `unknown attribute 'currency' for Txn` error.

**Solution:** I had accidentally added `currency: 'Currency'` to header_mappings. Removed it and only set currency in the process block using `to_currency` or `from_currency`.

### Challenge 4: Deciding Between amount vs from_amount/to_amount

**Problem:** When to use `amount/currency` vs explicit `from_amount/to_amount`?

**Solution:**
- Use `amount/currency` for deposits/withdrawals (BaseMapper converts based on sign)
- Use explicit `from_amount/to_amount` for trades
- Use explicit fields when grouping is involved

## What I Learned

1. **Read existing code first** - Spent time understanding DefaultMapper, AbraMapper, AnxproMapper before writing anything. This saved me hours.

2. **The 75/25 rule is real** - I spent most time analyzing CSVs and understanding transaction patterns, not coding. The actual code is quite short.

3. **Balance verification is crucial** - Used the Balance column in CoinSmart CSV and the dump files to verify I got the math right.

4. **Grouping is powerful** - The `by_date` grouping with 1-second window elegantly solved the multi-row trade problem.

5. **Sign patterns matter** - Negative amounts, positive amounts, and their combinations tell you what transaction type it is.

## Code Quality Decisions

1. **Kept it simple** - No custom `fetch_rows` or `parse_row` unless needed
2. **Used the DSL extensively** - Relied on built-in grouping and field mappings
3. **Clear comments** - Explained the "why" not just the "what"
4. **Production-ready** - Handles edge cases, skips summary rows, validates data

## Final Thoughts

This task perfectly simulated real-world work at Koinly. The CSVs had:
- Inconsistent formats ✅
- Summary rows that needed filtering ✅
- Multi-row transactions requiring grouping ✅
- Fees in different formats ✅

The key insight from the task description was correct: "The trickiest part that makes most candidates fail is to deeply understand the transaction structure in the CSV files."

I spent a LOT of time just staring at the CSV files, drawing out transaction flows on paper, and testing my assumptions against the Balance column. Only after I was confident I understood the data structure did I start coding.

The result: clean, minimal, production-ready code that handles all the edge cases.

**Time breakdown:**
- Understanding CSVs and transaction flow: ~2 hours
- Studying existing mappers and DSL: ~1 hour
- Implementing CoinSmart: ~30 minutes
- Debugging CoinSmart fees: ~30 minutes
- Implementing CoinMetro: ~30 minutes
- Debugging duplicate rows: ~30 minutes
- Testing and validation: ~30 minutes

**Total: ~5.5 hours**

Right in the expected range! And I feel confident explaining every decision I made.
