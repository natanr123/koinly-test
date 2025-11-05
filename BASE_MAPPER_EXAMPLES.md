# BaseMapper - Real-World Examples from Existing Mappers

## 1. DefaultMapper - Simple CSV with Processing

**File:** `/lib/crypto_importers/mappers/default_mapper.rb`

```ruby
class DefaultMapper < BaseMapper
  mappings [
    {
      id: 'sample',
      downcase_headers: true,
      determine_date_format: :not_american,
      required_headers: ['date', 'sent amount', 'sent currency', 'received amount', 'received currency'],
      optional_headers: ['fee amount', 'fee currency', 'net worth amount', 'net worth currency', 'label', 'description', 'txhash'],
      header_mappings: {
        date: 'date',
        from_amount: 'sent amount',
        from_currency: 'sent currency',
        to_amount: 'received amount',
        to_currency: 'received currency',
        fee_amount: 'fee amount',
        fee_currency: 'fee currency',
        net_worth_amount: 'net worth amount',
        net_worth_currency: 'net worth currency',
        fee_worth_amount: 'fee worth amount',
        fee_worth_currency: 'fee worth currency',
        label: 'label',
        description: 'description',
        txhash: 'txhash'
      },
      group: {
        by_date: 1,
        eligible: ->(_mapped, row) { row["Type"].blank? || row["Type"].match(/Buy|Sell/) },
      },
      process: ->(mapped, raw, _) do
        mapped[:label] = Txn::COST if raw["Type"] == "fee"
      end
    },
    # ... more mappings ...
  ]
end
```

**Key Features:**
- Simple header mapping with all fields
- `downcase_headers: true` for flexible matching
- `determine_date_format: :not_american` for European dates
- Grouping by 1-second intervals
- Simple process lambda to mark fees with COST label

---

## 2. CoinsmartMapper - Grouping with Processing

**File:** `/lib/crypto_importers/mappers/coinsmart_mapper.rb`

```ruby
class CoinsmartMapper < BaseMapper
  tag Tag::COINSMART
  mappings [
    {
      id: 'coinsmart-transactions',
      determine_date_format: true,
      required_headers: ['Credit', 'Debit', 'Transaction Type', 'Reference Type', 'Product', 'Balance', 'Time Stamp'],
      header_mappings: {
        date: 'Time Stamp',
        currency: 'Product',
      },
      group: {
        by_date: 1,
        eligible: ->(mapped, row) { row['Reference Type'] == 'Trade' },
      },
      process: ->(mapped, raw, _) do
        # Skip total summary rows at the end of the CSV
        mapped[:skip] = true if raw['Product']&.match(/^Total/)

        # Use amount/currency pattern - BaseMapper will convert to from/to based on sign
        mapped[:amount] = raw['Credit'].clean_d if raw['Credit'].present?
        mapped[:amount] = -raw['Debit'].clean_d if raw['Debit'].present?

        # Mark fees so grouping can handle them properly
        mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
      end
    }
  ]
end
```

**Key Features:**
- Class-level `tag` for wallet matching
- Minimal `header_mappings` (let amounts auto-convert)
- `eligible` filter to group only trade transactions
- Complex process logic with skipping and labeling
- Fee detection for separate grouping

---

## 3. AbraMapper - Dynamic Headers & Grouping

**File:** `/lib/crypto_importers/mappers/abra_mapper.rb`

```ruby
class AbraMapper < BaseMapper
  tag Tag::ABRA
  mappings [
    {
      id: 'abra-transactions',
      determine_date_format: true,
      required_headers: ['Transaction date (UTC)', 'Transaction ID', 'Transaction type', 'Description', 'Product'],
      optional_headers: ['Gross Quantity', 'Network Fees', 'Fees', 'Net Quantity', 'Quantity', 'Net Amount (USD)', 'Amount (USD)'],
      header_mappings: {
        date: 'Transaction date (UTC)',
        amount: ['Net Quantity', 'Quantity'],  # FALLBACK - tries Net first, then Quantity
        currency: 'Product',
        txhash: 'Transaction ID',
        description: 'Description',
      },
      group: {
        by_hash: ->(mapped, row) { row['Transaction ID'] },
        eligible: ->(mapped, row) { row['Transaction type'].match(/Buy|Sell/) },
      }
    },
  ]

  def fetch_rows(headers, spreadsheet)
    # Detect which amount column exists (dynamic based on file)
    @amount_header = headers.find { |header| header.match(/Amount \(\w+\)/) }
    @currency = @amount_header.match(/Amount \((\w+)\)/)[1]
    super
  end

  def parse_row(mapped_row, raw_row, _)
    # Add computed fields from dynamic header
    mapped_row[:net_worth_amount] = raw_row[@amount_header]
    mapped_row[:net_worth_currency] = @currency

    case raw_row['Transaction type'].downcase
    when 'outbound transfer', 'sell'
      mapped_row[:amount] = -mapped_row[:amount].clean_d
      # override the net worth of 'sell' with the buys worth
      mapped_row[:net_worth_amount] = mapped_row[:net_worth_currency] = nil if raw_row['Transaction type'] == 'Sell'
    when 'inbound transfer', 'buy'
    else
      mapped_row.merge!(error: log_error("unknown abra txn type #{raw_row['Transaction type']}"))
    end
    mapped_row
  end
end
```

**Key Features:**
- Fallback array for `amount` field (tries multiple headers)
- `by_hash` grouping using transaction ID
- `fetch_rows` override to detect dynamic headers
- `parse_row` override to add computed fields
- Complex business logic for transaction type handling

---

## 4. KrakenMapper - Complex Multi-Row Merging

**File:** `/lib/crypto_importers/mappers/kraken_mapper.rb` (excerpt)

```ruby
class KrakenMapper < BaseMapper
  tag Tag::KRAKEN
  mappings [
    {
      id: 'kraken-ledgers',
      required_headers: ['txid', 'refid', 'time', 'type', 'aclass', 'asset', 'amount', 'fee', 'balance']
    },
    {
      id: 'kraken-futures',
      required_headers: ['uid','dateTime','account','type','symbol','change','new balance','realized pnl','fee','realized funding','collateral'],
      header_mappings: {
        date: 'dateTime',
        currency: 'symbol',
        amount: 'change',
        external_id: 'uid',
      },
      row_defaults: {
        label: Txn::REALIZED_GAIN
      },
      process: -> (mapped, raw, _) do
        mapped[:skip] = true if raw['type'] != 'futures trade' || raw['symbol'].include?('_')
      end
    }
  ]

  # Complex custom fetch_rows to merge multi-row trades
  def fetch_rows(header, spreadsheet)
    rows = super
    return rows if mapping[:id] == 'kraken-futures'

    @date_format = TxnHelper.determine_date_format(rows.sample(100).map{ |row| row['time'] })

    trades = {}
    staking_txns = []
    new_rows = rows.map do |row|
      next if row['txid'].blank?
      if row['asset'].end_with?('.S')
        staking_txns << row
        next
      end

      mapped_row = {
        date: parse_date(row['time']),
        external_id: row['txid'],
        external_data: row,
      }
      amount = row['amount'].clean_d - row['fee'].clean_d

      case row['type']
      when 'deposit', 'withdrawal', 'adjustment'
        mapped_row.merge!(currency: row['asset'], amount: amount)
      when 'transfer'
        label = Txn::AIRDROP
        label = Txn::FORK if row['asset'] == 'BCH' || row['asset'] == 'BSV'
        label = nil if amount < 0
        mapped_row.merge!(currency: row['asset'], amount: amount, label: label)
      when 'staking'
        mapped_row.merge!(currency: row['asset'], amount: amount, label: Txn::STAKING)
      when 'margin', 'settled'
        next if amount.zero?
        mapped_row.merge!(currency: row['asset'], amount: amount, label: Txn::REALIZED_GAIN)
      when 'rollover'
        next if amount.zero?
        mapped_row.merge!(currency: row['asset'], amount: amount, label: Txn::MARGIN_INTEREST_FEE, txdest: 'Kraken Rollover Fees', group_name: 'rollover_fees')
      when 'trade'
        # Accumulate trade parts to be merged later
        trades[row['refid']] ||= []
        trades[row['refid']] << row
        next
      else
        mapped_row[:error] = "#{row['type']} not supported"
      end
      mapped_row
    end.compact

    # Complex trade merging logic...
    trades.each do |k, trade|
      # ... merge trade parts ...
    end

    new_rows
  end

  def parse_row(mapped_row, raw_row, _)
    return mapped_row if mapping[:id] == 'kraken-futures'
    raw_row  # Return raw data since fetch_rows did the processing
  end
end
```

**Key Features:**
- Multiple mappings with different requirements
- `row_defaults` for setting common label
- Very complex `fetch_rows` that merges trades from separate ledger entries
- `parse_row` returns raw_row (data already processed in fetch_rows)
- Handles multiple transaction types with different logic
- Filters staking transactions and validates data
- Custom date parsing with detected format

---

## 5. ZelcoreMapper - File Validation

**File:** `/lib/crypto_importers/mappers/zelcore_mapper.rb`

```ruby
class ZelcoreMapper < BaseMapper
  tag Tag::ZELCORE_WALLET
  mappings [
    {
      id: 'zelcore-txns',
      required_headers: ['txid','formattedDate','timestamp','amount','direction'],
      header_mappings: {
        date: 'timestamp',
        amount: 'amount',
        txhash: 'txid'
      }
    }
  ]

  def parse_row(mapped_row, raw_row, options)
    # Extract currency from file name (required for this exchange)
    currency = currency_from_file_name options[:file_name]
    mapped_row[:currency] = currency
    mapped_row[:error] = "Zelcore file name must be in this format: XYZ_transactions.csv. Redownload or rename the file and try again." unless currency
    mapped_row
  end

  def currency_from_file_name(file_name)
    @name ||= file_name.match(/([A-Z]+)_transactions/).to_a.second # XYZ_transactions_Username.csv
  end
end
```

**Key Features:**
- Minimal configuration (just headers and basic mappings)
- `parse_row` override to validate file naming convention
- Uses file_name from options
- Dynamic currency detection

---

## 6. CoinmetroMapper - Conditional Processing

**File:** `/lib/crypto_importers/mappers/coinmetro_mapper.rb`

```ruby
class CoinmetroMapper < BaseMapper
  tag Tag::COINMETRO
  mappings [
    {
      id: 'coinmetro-transactions',
      determine_date_format: true,
      required_headers: ['Currency', 'Date', 'Description', 'Amount', 'Fees', 'Price', 'Pair', 'Other Currency', 'Other Amount'],
      optional_headers: ['IBAN', 'Transaction Hash', 'Additional Info'],
      header_mappings: {
        date: 'Date',
        description: 'Description',
        amount: 'Amount',
        currency: 'Currency',
        fee_amount: 'Fees',
        fee_currency: 'Currency',
      },
      process: ->(mapped, raw, _) do
        # Skip duplicate trade rows in XCM file (each trade appears twice with opposite signs)
        if raw['Description']&.match(/Order/) && raw['Amount'].clean_d < 0
          mapped[:skip] = true
        end

        # For trades, handle the "other side" of the transaction
        if raw['Description']&.match(/Order/) && raw['Other Amount'].present?
          other_amount = raw['Other Amount'].clean_d
          mapped[:from_amount] = other_amount.abs
          mapped[:from_currency] = raw['Other Currency']
        end
      end
    }
  ]
end
```

**Key Features:**
- Handles duplicate rows by skipping with condition
- Complex process logic to extract alternative from/to from "Other" columns
- Null-safe pattern matching with `&.match`

---

## Pattern Summary

### Pattern 1: Simple CSV + Processing
Used by: DefaultMapper
- Basic header mappings
- Single process lambda for validation/modification
- Optional grouping

### Pattern 2: Custom Row Fetching
Used by: KrakenMapper, AnxproMapper
- Override fetch_rows to merge/transform rows
- Complex business logic before mapping
- Often return raw_row from parse_row

### Pattern 3: Dynamic Detection
Used by: AbraMapper, ZelcoreMapper
- Detect column names or data dynamically
- Override parse_row to add computed fields
- Validate file format

### Pattern 4: Grouping with Filtering
Used by: CoinsmartMapper, AbraMapper
- by_date or by_hash grouping
- eligible filter to exclude certain rows
- Optional on_conflict handler

### Pattern 5: Conditional Transformation
Used by: CoinmetroMapper, CoinsmartMapper
- Complex process lambda with multiple conditions
- Skip duplicate rows
- Restructure data based on content

---

## Common Pitfalls & Best Practices

### Do:
- Use `determine_date_format` when dates might be ambiguous
- Set `downcase_headers: true` for flexible matching
- Use fallback arrays: `amount: ['Net Quantity', 'Quantity']`
- Mark fees with `Txn::COST` label for proper grouping
- Use `eligible` filters to exclude non-trade rows from grouping
- Provide optional_headers for documentation

### Don't:
- Create multiple rows in process lambda (use parse_row instead, or fetch_rows)
- Forget to set `external_id` or `txhash` when data is available
- Use `determine_date_format: true` without considering locale
- Modify raw_row in process lambda (it's immutable internally)
- Skip grouping configuration when file has multi-row trades

---

## Testing & Debugging

Access debug information:
- `options[:file_name]` - current file being imported
- `options[:idx]` - row index in spreadsheet
- `raw_row` - original CSV/spreadsheet row
- `mapped_row` - mapped transaction data
- `@results` - import results (counts, errors, skipped)

Set error for debugging:
```ruby
mapped[:error] = "Debug: #{raw_row.inspect}"
```

Log errors:
```ruby
log_error("Message", data: raw_row)  # Sends to Rollbar
```
