# BaseMapper DSL Analysis

## Overview
The BaseMapper is a base class that provides a declarative DSL for mapping CSV/spreadsheet data to transaction format. It uses class-level DSL methods to define mappings and instance methods to customize behavior.

---

## 1. CLASS-LEVEL DSL OPTIONS (In `mappings` array)

### A. Core Identification & Metadata

#### `id` (String, REQUIRED)
- Unique identifier for this mapping configuration
- Used to select which mapping to apply during import
- Example: `id: 'kraken-trades'`

#### `tag` (String, used at class level)
- Symbol tag that identifies the importer/exchange
- Set on mapper class: `tag Tag::KRAKEN`
- Used for symbol alias matching and wallet tag validation
- Accessed via `mapping[:importer_tag]` or `self.class.tag`
- Can be overridden per mapping with `importer_tag` option

#### `importer_tag` (String, optional)
- Override the class-level tag for a specific mapping
- Example: `importer_tag: Tag::TRX_MARKET`

---

### B. Header Validation & Processing

#### `required_headers` (Array of Strings, REQUIRED)
- List of header names that MUST be present in the CSV
- Used for confidence scoring to determine if file matches this mapping
- Example: `required_headers: ['date', 'sent amount', 'sent currency', 'received amount', 'received currency']`

#### `optional_headers` (Array of Strings, optional)
- List of header names that are optional but supported
- Not strictly required for mapping to proceed
- Used for documentation and validation
- Example: `optional_headers: ['fee amount', 'fee currency', 'net worth amount']`

#### `downcase_headers` (Boolean, optional)
- Whether to downcase all header names before matching
- Applied via `TxnHelper.printable_string(k, downcase_headers)`
- Example: `downcase_headers: true`

#### `header_row` (Integer or Proc, optional)
- Specifies which row contains the headers (for files with multiple header rows)
- If Integer: row index (relative to empty rows removed)
- If Proc: called with (rows) and returns row index
- Default: 0 (first non-empty row after skipping initial empty rows)
- Example: `header_row: 1` or `header_row: ->(rows) { find_header_row_idx(rows) }`

#### `header_mappings` (Hash, required for standard imports)
- Maps internal field names to CSV column names
- Keys: internal field names (date, from_amount, from_currency, etc.)
- Values: column name (String) OR array of fallback column names (tries in order)
- Fallback array example: `amount: ['Net Quantity', 'Quantity']`
```ruby
header_mappings: {
  date: 'Date',
  from_amount: 'sent amount',
  from_currency: 'sent currency',
  to_amount: 'received amount',
  to_currency: 'received currency',
  fee_amount: 'fee amount',
  fee_currency: 'fee currency',
}
```

**Valid header_mappings fields:**
- Core: `date`, `from_amount`, `from_currency`, `to_amount`, `to_currency`
- Fees: `fee_amount`, `fee_currency`
- Alternatives: `amount`, `currency` (for deposits/withdrawals, converted based on sign)
- Pricing: `pair`, `type`, `amount`, `unit_price`, `total_price` (for trade pair parsing)
- Additional: `label`, `description`, `txhash`, `external_id`, `to_wallet`, `from_wallet`, `margin`
- Net worth: `net_worth_amount`, `net_worth_currency`, `fee_worth_amount`, `fee_worth_currency`

---

### C. Row Defaults & Processing

#### `row_defaults` (Hash, optional)
- Default values merged into every mapped row
- Applied before the process lambda
- Example: `row_defaults: { label: Txn::REALIZED_GAIN }`

#### `process` (Proc/Lambda, optional)
- Receives: `(mapped_row, raw_row, options)`
- Called after header_mappings applied and row_defaults merged
- Used to transform, validate, or skip rows
- Can set `mapped[:skip]` to skip/error the row
- Example:
```ruby
process: ->(mapped, raw, _) do
  mapped[:skip] = true if raw['Progress'] == '0.00%'
  mapped[:total_price].gsub!(',', '')
  mapped[:amount].gsub!(',', '')
end
```

**Process lambda return patterns:**
- Modify `mapped` in-place and implicitly return it
- Set `mapped[:skip] = true` to skip the row silently
- Set `mapped[:skip] = "reason string"` to skip with explanation
- Set `mapped[:error] = "reason"` to mark row as failed

---

### D. File Matching (Confidence Scoring)

#### `options` (Hash, optional)
Container for additional options. Nested options include:

#### `options[:tag_required]` (Boolean, optional)
- If true: wallet_tag must match mapping_tag for file to be considered
- Default: false (tag matching is preferred but not required)
- Raises confidence score to 0 if tag doesn't match when true

#### `options[:file_name_in]` (Array of Strings, optional)
- List of strings to check if they appear in the file name (case-insensitive)
- If any match, adds 10 to confidence score
- Example: `file_name_in: ['kraken', 'export']`

#### `options[:file_name_not_in]` (Array of Strings, optional)
- List of strings that must NOT appear in the file name
- If any found, returns confidence score 0
- Example: `file_name_not_in: ['test', 'backup']`

---

### E. Date & Format Handling

#### `determine_date_format` (Boolean or Symbol, optional)
- `true` or `:american` - auto-detect date format, assume American format by default (MM/DD/YYYY)
- `:not_american` - auto-detect but assume non-American format (DD/MM/YYYY)
- When enabled:
  - Samples first 100 rows to determine format via `TxnHelper.determine_date_format`
  - Converts all dates using detected format
  - Skips rows where date can't be parsed
- Example: `determine_date_format: true` or `determine_date_format: :not_american`

---

### F. Grouping/Multi-Row Consolidation

#### `group` (Hash, optional)
- Consolidates multiple rows into single transactions
- Used for exchanges that split trades into multiple ledger entries
- Syntax:
```ruby
group: {
  by_date: SECONDS,          # Group by time interval (in seconds)
  by_hash: PROC,             # Group by custom key (receives mapped_row and raw_row)
  eligible: PROC,            # Filter which rows are eligible for grouping
  on_conflict: PROC          # Handle conflicts when groups have mixed currencies
}
```

**Options in `group`:**

##### `by_date` (Integer, optional)
- Groups rows within N seconds of each other
- Example: `by_date: 1` (groups rows within 1 second)
- Example: `by_date: 60` (groups rows within 1 minute)

##### `by_hash` (Proc, optional)
- Custom grouping key function
- Signature: `->(mapped_row, raw_row) { key_value }`
- Groups rows with same key together
- Example: `->(mapped, row) { row['Transaction ID'] }`

##### `eligible` (Proc, optional)
- Filter which rows are eligible for grouping
- Signature: `->(mapped_row, raw_row) { boolean }`
- Only rows matching predicate are grouped (others passed through unchanged)
- Example: `->(mapped, row) { row['Transaction type'].match(/Buy|Sell/) }`

##### `on_conflict` (Proc, optional)
- Called when grouped rows have mixed currencies (conflict resolution)
- Signature: `->(group) { array_of_groups }`
- Receives conflicted group and returns array of groups to process separately
- If not provided, conflicted groups are split and each row added separately

**Grouping resolution logic:**
1. Groups rows by specified criteria (date intervals and/or hash keys)
2. For each group, validates all rows have same from_currency and to_currency
3. Sums amounts, takes first fee, first txhash/external_id, merges descriptions
4. Preserves non-groupable rows unchanged
5. Can call `on_conflict` to re-group on conflict

---

### G. Special Service Handling

#### `is_swap_service` (Boolean, optional)
- For services that convert between coins (e.g., Changelly, Safello)
- Splits a single row into [deposit, swap, withdrawal] transactions
- Example: `is_swap_service: true`
- Creates:
  - Deposit: `to_currency` = original from_currency, `to_amount` = original from_amount
  - Swap: the original row
  - Withdrawal: `from_currency` = original to_currency, `from_amount` = original to_amount

---

### H. Price/Pair Information

#### `known_quotes` (Array or method, optional)
- List of known quote currencies that don't have separators
- Used when pair string is like "BATUSD" instead of "BAT/USD"
- Set in mapping: `known_quotes: ['USD', 'BTC']`
- Or override method: `def known_quotes; ['USD', 'BTC']; end`
- Default: empty array (all pairs have separators)

---

### I. Error Handling

#### `error` (String, optional)
- Custom error message shown if required headers are missing
- Used instead of generic header mismatch message
- Example: `error: 'Please upload the Kraken Ledgers file!'`

---

## 2. INSTANCE METHODS THAT CAN BE OVERRIDDEN

### Custom Row Fetching

#### `fetch_rows(header, spreadsheet)`
- Default: converts spreadsheet rows starting after header row to array of hashes
- Override to: customize row parsing, merge rows, filter data
- Must return: Array of Hash-like objects (converted via `convert_array_to_row`)
- Return raw rows if overriding `parse_row` to return raw_row
- Examples in mappers:
  - KrakenMapper: merges multi-row trades into single transaction
  - AnxproMapper: groups trade orders by date
  - AbraMapper: detects amount header dynamically

#### `parse_row(mapped_row, raw_row, options)`
- Called after `apply_mapping` if mapped_row is a Hash
- Receives: (mapped_row, raw_row, options with :file_name, :idx)
- Default: returns mapped_row unchanged
- Used for: custom transformations, adding computed fields
- Return options:
  - Return mapped_row: proceed with the row
  - Return raw_row: use raw data (used with custom fetch_rows)
  - Return string/nil: skip the row
  - Return Hash with `:error` key: mark row as failed
- Examples:
  - AbraMapper: adds net_worth fields based on amount header detection
  - ZelcoreMapper: extracts currency from file name and validates format

### Known Quotes

#### `known_quotes` (method override)
- Default: returns empty array
- Override to return: Array of known quote currencies
- Used for: parsing pair strings without separators
- Example:
```ruby
def known_quotes
  ['USD', 'USDT', 'BTC']
end
```

---

## 3. RESULT TRACKING

The mapper maintains a results hash with:
- `total_count`: total rows processed
- `skipped_count`: rows skipped (via mapped[:skip])
- `duplicate_count`: duplicate transactions
- `error_count`: rows with errors
- `success_count`: successfully imported
- `bad_rows`: array of {id, row, message} for first 50 errors
- `errors`: hash of error messages with counts
- `skipped`: hash of skip reasons with counts

Access via: `@results` or `results[:key]`

---

## 4. VALIDATION FLOW

### Confidence Scoring (File Matching)
1. Check required_headers present in file
2. Validate downcase_headers if enabled
3. Check tag_required if enabled
4. Check file_name_in/file_name_not_in patterns
5. Score = 10 + (10 if name_in) + (required_headers.count) + (100 if tag_matches)

### Row Import Flow
1. Apply header_mappings
2. Merge row_defaults
3. Execute process lambda (if present)
4. Check for mapped[:skip] (skip or error)
5. For swap services: create_swap_txns
6. Handle deposits/withdrawals and fees
7. Apply grouping if configured
8. Finalize fields (validate date, currencies, amounts)
9. Sync transaction via adapter

---

## 5. SPECIAL FIELDS & CONVENTIONS

### Automatic Conversions
- `amount` (positive/negative) → `to_amount`/`from_amount` based on sign
- `currency` → `to_currency` or `from_currency` based on amount sign
- `pair` + `type` + `amount` → `from_currency`/`to_currency` via trade params converter

### Reserved Field Names
- `skip`: Boolean or string - skips row if truthy
- `error`: String - marks row as failed with message
- `date_adjust`: Time delta - adjusts date after normalization
- `label`: Transaction label (e.g., Txn::COST, Txn::STAKING)
- `external_data`: Raw row data preserved for debugging
- `external_id`: Exchange transaction ID
- `txhash`: Blockchain transaction hash
- `importer_tag`: Which importer/exchange (set automatically)
- `default_timezone`: Timezone for date normalization

### Detected Fields
- `margin`: Boolean flag (if any grouped row has margin)
- `default_timezone`: Set from options[:timezone] if provided
- `importer_tag`: Auto-set from mapping[:importer_tag] || tag || wallet

---

## 6. USAGE PATTERNS FROM MAPPERS

### Simple CSV Mapping (DefaultMapper)
```ruby
mappings [
  {
    id: 'sample',
    downcase_headers: true,
    determine_date_format: :not_american,
    required_headers: ['date', 'sent amount', ...],
    optional_headers: ['fee amount', ...],
    header_mappings: { date: 'date', from_amount: 'sent amount', ... },
    process: ->(mapped, raw, _) do
      mapped[:label] = Txn::COST if raw["Type"] == "fee"
    end
  }
]
```

### Grouping Rows (CoinsmartMapper)
```ruby
mappings [
  {
    id: 'coinsmart-transactions',
    determine_date_format: true,
    required_headers: ['Credit', 'Debit', ...],
    header_mappings: { date: 'Time Stamp', currency: 'Product' },
    group: {
      by_date: 1,
      eligible: ->(mapped, row) { row['Reference Type'] == 'Trade' },
    },
    process: ->(mapped, raw, _) do
      mapped[:skip] = true if raw['Product']&.match(/^Total/)
      mapped[:amount] = raw['Credit'].clean_d if raw['Credit'].present?
      mapped[:amount] = -raw['Debit'].clean_d if raw['Debit'].present?
      mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
    end
  }
]
```

### Grouping by Hash (AbraMapper)
```ruby
group: {
  by_hash: ->(mapped, row) { row['Transaction ID'] },
  eligible: ->(mapped, row) { row['Transaction type'].match(/Buy|Sell/) },
}
```

### Custom Row Processing (KrakenMapper)
- Override `fetch_rows` to merge trades from multiple ledger entries
- Override `parse_row` to return raw_row when custom fetch_rows is used

### Custom Validation (ZelcoreMapper)
- Override `parse_row` to extract currency from filename
- Validate file format and set error if invalid

---

## 7. IMPORTANT NOTES

### Header Mapping Fallbacks
Header mappings can use arrays for fallback values:
```ruby
amount: ['Net Quantity', 'Quantity']
```
The mapper tries each in order and uses the first present value.

### Process Lambda Access
The process lambda receives three parameters:
- `mapped_row` - the mapped data hash (can be modified in-place)
- `raw_row` - original row from CSV
- `options` - import options including :file_name, :idx

### Row Skipping Patterns
```ruby
# Skip silently
mapped[:skip] = true

# Skip with message shown to user
mapped[:skip] = "reason for skipping"

# Mark as failed (counted in error_count, shown to user)
mapped[:error] = "reason for failure"
```

### Grouping Behavior
- Only rows matching `eligible` predicate are grouped
- All other rows passed through unchanged
- Grouped rows are merged by summing amounts and taking first of other fields
- If currencies conflict and no `on_conflict` handler: all rows added separately

### Date Handling
- If `determine_date_format` enabled: first 100 rows sampled to detect format
- Dates converted to normalized datetime format
- If date can't be parsed: row marked as failed ("cant determine date")
- `date_adjust` field added to row: gets added to final date after normalization

