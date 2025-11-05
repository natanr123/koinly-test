# BaseMapper DSL - Quick Reference

## Essential DSL Options (mappings array)

### Required
```ruby
id: 'unique-id'                                      # Mapping identifier
required_headers: ['col1', 'col2']                   # Must exist in file
```

### Most Common
```ruby
header_mappings: {
  date: 'Date Column',
  from_amount: 'Sent Amount',
  from_currency: 'Sent Currency',
  to_amount: 'Received Amount',
  to_currency: 'Received Currency',
}
```

### Optional Helpers
```ruby
downcase_headers: true                               # Lowercase all headers before matching
determine_date_format: true                          # Auto-detect date format (American MM/DD/YYYY)
determine_date_format: :not_american                 # Auto-detect (European DD/MM/YYYY)
optional_headers: ['fee amount', 'description']      # Nice-to-have fields
row_defaults: { label: Txn::COST }                   # Default values for all rows
```

### Processing
```ruby
process: ->(mapped, raw, options) do
  # Transform, validate, or skip rows
  mapped[:skip] = true if some_condition             # Skip row silently
  mapped[:skip] = "reason"                           # Skip with message
  mapped[:error] = "reason"                          # Mark as failed
end
```

## Grouping/Consolidation (for multi-row trades)

### Group by time
```ruby
group: {
  by_date: 1,                                        # Group rows within 1 second
  eligible: ->(mapped, row) { row['Type'] == 'Trade' },
}
```

### Group by custom key
```ruby
group: {
  by_hash: ->(mapped, row) { row['Transaction ID'] },
  eligible: ->(mapped, row) { row['Type'].match(/Buy|Sell/) },
}
```

### Both together
```ruby
group: {
  by_date: 60,
  by_hash: ->(mapped, row) { row['Date'] },
  eligible: ->(mapped, row) { row['Type'] == 'Trade' },
  on_conflict: ->(group) { split_group_logic(group) },  # Handle currency conflicts
}
```

## File Matching (Confidence Scoring)

```ruby
options: {
  tag_required: true,                                # Wallet tag must match
  file_name_in: ['kraken', 'export'],               # File name must contain one of these
  file_name_not_in: ['test', 'backup'],             # File name must not contain these
}
```

## Override Methods

### Custom row fetching
```ruby
def fetch_rows(header, spreadsheet)
  # Custom logic to parse/merge rows
  rows = super  # Call parent implementation
  # ... transform rows ...
  rows          # Return Array of Hash-like objects
end
```

### Custom row post-processing
```ruby
def parse_row(mapped_row, raw_row, options)
  # Add computed fields
  mapped_row[:custom_field] = compute_from(raw_row)
  mapped_row[:error] = "validation failed" if bad?
  mapped_row  # Return modified row
end
```

### Known quote currencies (for pair parsing)
```ruby
def known_quotes
  ['USD', 'USDT', 'BTC']  # For pairs like BATUSD → BAT/USD
end
```

## Header Mapping Fields

### Core Transaction Fields
- `date`, `from_amount`, `from_currency`, `to_amount`, `to_currency`
- `fee_amount`, `fee_currency`
- `amount`, `currency` (auto-converts based on sign)

### Pricing/Trading
- `pair`, `type`, `unit_price`, `total_price`
- `label`, `description`, `txhash`, `external_id`

### Wallets & Margins
- `to_wallet`, `from_wallet`, `margin`

### Net Worth Tracking
- `net_worth_amount`, `net_worth_currency`
- `fee_worth_amount`, `fee_worth_currency`

### Fallback Values (arrays)
```ruby
header_mappings: {
  amount: ['Net Quantity', 'Quantity'],  # Try Net Quantity first, then Quantity
}
```

## Special Patterns

### Skip vs Error
```ruby
mapped[:skip] = true              # Silent skip (not counted in errors)
mapped[:skip] = "reason"          # Skip with user message
mapped[:error] = "reason"         # Count in error_count, show to user
```

### Swap Services (converts between coins)
```ruby
is_swap_service: true             # Splits into deposit+swap+withdrawal
```

### Date Adjustment
```ruby
# In process lambda:
mapped[:date_adjust] = 1.hour     # Adjust final date by this amount
```

### Access Row Index & File Name
```ruby
process: ->(mapped, raw, options) do
  file_name = options[:file_name]
  row_index = options[:idx]
  # ...
end
```

## Class Setup

```ruby
class MyMapper < BaseMapper
  tag Tag::MY_EXCHANGE                    # Class-level exchange identifier
  
  mappings [
    # Array of mapping configurations
    { id: 'mapping-1', ... },
    { id: 'mapping-2', ... },
  ]
  
  # Optional: override methods
  def fetch_rows(header, spreadsheet)
    # Custom row parsing
  end
  
  def parse_row(mapped_row, raw_row, options)
    # Custom validation/transformation
  end
  
  def known_quotes
    ['USD']
  end
end
```

## Results Tracking

After import, access results via:
```ruby
results[:total_count]       # Total rows processed
results[:success_count]     # Successfully imported
results[:skipped_count]     # Rows skipped (mapped[:skip])
results[:error_count]       # Rows with errors
results[:duplicate_count]   # Duplicate transactions
results[:bad_rows]          # Array of {id, row, message}
results[:errors]            # Hash of error messages → counts
results[:skipped]           # Hash of skip reasons → counts
```

## Common Mapper Examples

### DefaultMapper (Simple CSV)
- Maps headers to fields directly
- Single process lambda to validate/skip rows
- No custom fetching

### KrakenMapper (Complex)
- Custom `fetch_rows` to merge multi-row trades
- Custom `parse_row` returning raw data
- Handles multiple mapping variants

### AbraMapper (Grouping)
- Groups trades by transaction ID
- Dynamic amount header detection
- Custom `parse_row` for net worth calculation

### CoinsmartMapper (Grouping)
- Groups by time interval
- Filters eligible rows for grouping
- Handles Credit/Debit as amount +/-

### ZelcoreMapper (Validation)
- Extracts currency from file name
- Validates file format in `parse_row`
