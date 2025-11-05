# BaseMapper Analysis Summary

## Documents Generated

This analysis extracted comprehensive documentation about the BaseMapper DSL and created three detailed documents:

### 1. **BASE_MAPPER_DSL_ANALYSIS.md** (15 KB)
Complete technical reference covering:
- All DSL options in the `mappings` array
- Header validation and processing options
- Date/format handling (determine_date_format)
- Grouping/consolidation patterns
- File matching and confidence scoring
- Instance methods that can be overridden
- Special fields and conventions
- Result tracking

### 2. **BASE_MAPPER_QUICK_REFERENCE.md** (7 KB)
Quick lookup guide with:
- Essential DSL options at a glance
- Common grouping patterns
- File matching options
- Override method signatures
- Header mapping field types
- Special patterns (skip/error, swap services, date adjustment)
- Result tracking fields
- Example mapper patterns

### 3. **BASE_MAPPER_EXAMPLES.md** (12 KB)
Real-world code examples from actual mappers:
- DefaultMapper (Simple CSV with processing)
- CoinsmartMapper (Grouping with processing)
- AbraMapper (Dynamic headers & grouping)
- KrakenMapper (Complex multi-row merging)
- ZelcoreMapper (File validation)
- CoinmetroMapper (Conditional transformation)
- Pattern summary and best practices

---

## Key Findings

### DSL Options Hierarchy

**Required for any mapping:**
- `id` - Unique mapping identifier
- `required_headers` - Headers that must exist in file

**Core mapping:**
- `header_mappings` - Maps CSV columns to internal fields

**Common optional:**
- `downcase_headers` - Flexible header matching
- `determine_date_format` - Auto-detect and convert dates
- `optional_headers` - Documentation of supported fields
- `process` - Lambda to transform/validate/skip rows
- `row_defaults` - Default values for all rows

**Advanced features:**
- `group` - Consolidate multi-row transactions
- `header_row` - Specify header row position (Integer or Proc)
- `importer_tag` - Override class-level tag
- `options` - File matching criteria (tag_required, file_name_in, file_name_not_in)
- `is_swap_service` - Split into deposit/swap/withdrawal
- `known_quotes` - Quote currencies without separators
- `error` - Custom error message for missing headers

### Grouping Pattern

Three ways to group rows:

1. **By time interval:**
   ```ruby
   group: { by_date: 1 }  # Group rows within 1 second
   ```

2. **By custom key:**
   ```ruby
   group: { by_hash: ->(mapped, row) { row['ID'] } }
   ```

3. **With filtering:**
   ```ruby
   group: {
     by_date: 1,
     eligible: ->(mapped, row) { row['Type'] == 'Trade' }
   }
   ```

### Override Methods

Three key instance methods:

1. **`fetch_rows(header, spreadsheet)`** - Transform rows before mapping
2. **`parse_row(mapped_row, raw_row, options)`** - Transform rows after mapping
3. **`known_quotes()`** - Define quote currencies for pair parsing

### Processing Flow

```
1. Apply header_mappings
2. Merge row_defaults
3. Execute process lambda
4. Check for mapped[:skip] or mapped[:error]
5. Handle deposits/withdrawals/fees
6. Apply grouping if configured
7. Finalize and validate fields
8. Sync transaction
```

### Row Control Patterns

```ruby
# Skip silently (not counted in error_count)
mapped[:skip] = true

# Skip with user-visible reason
mapped[:skip] = "reason string"

# Mark as failed error
mapped[:error] = "reason string"
```

### Grouping Resolution

When rows are grouped:
1. Validates all rows have same from/to currencies
2. Sums amounts from same currency
3. Takes first of non-summed fields (txhash, external_id)
4. Merges descriptions
5. If conflict (mixed currencies): calls `on_conflict` handler or returns rows separately

---

## Patterns Found in Mappers

### Pattern 1: Simple CSV
- DefaultMapper
- Minimal configuration
- Process lambda for validation
- Standard header_mappings

### Pattern 2: Custom Fetching
- KrakenMapper, AnxproMapper
- Override `fetch_rows` for complex merging
- Return raw_row from `parse_row`

### Pattern 3: Dynamic Detection
- AbraMapper, ZelcoreMapper
- Detect columns/format dynamically
- Add computed fields in `parse_row`

### Pattern 4: Grouping
- CoinsmartMapper, AbraMapper
- Use `eligible` to filter groupable rows
- by_date or by_hash grouping

### Pattern 5: Conditional Transformation
- CoinmetroMapper
- Complex process logic
- Skip duplicates, restructure data

---

## Header Mapping Fields

**Core fields:**
- date, from_amount, from_currency, to_amount, to_currency
- fee_amount, fee_currency
- amount (converts based on sign), currency

**Trade fields:**
- pair, type, unit_price, total_price
- label, description, txhash, external_id

**Advanced:**
- net_worth_amount, net_worth_currency
- fee_worth_amount, fee_worth_currency
- to_wallet, from_wallet, margin

**Special:**
- skip, error (control row processing)
- date_adjust (adjust final date)
- external_data (preserve raw data)

---

## Mapper Files Analyzed

1. `/home/natan/workruby/koinly/lib/crypto_importers/mappers/base_mapper.rb` (577 lines)
2. `/home/natan/workruby/koinly/lib/crypto_importers/mappers/default_mapper.rb`
3. `/home/natan/workruby/koinly/lib/crypto_importers/mappers/kraken_mapper.rb`
4. `/home/natan/workruby/koinly/lib/crypto_importers/mappers/coinmetro_mapper.rb`
5. `/home/natan/workruby/koinly/lib/crypto_importers/mappers/anxpro_mapper.rb`
6. `/home/natan/workruby/koinly/lib/crypto_importers/mappers/abra_mapper.rb`
7. `/home/natan/workruby/koinly/lib/crypto_importers/mappers/coinsmart_mapper.rb`
8. `/home/natan/workruby/koinly/lib/crypto_importers/mappers/zelcore_mapper.rb`

---

## Quick Start Template

```ruby
class MyMapper < BaseMapper
  tag Tag::MY_EXCHANGE
  
  mappings [
    {
      id: 'my-transactions',
      downcase_headers: true,
      determine_date_format: true,
      required_headers: ['Date', 'From Amount', 'From Currency', 'To Amount', 'To Currency'],
      optional_headers: ['Fee Amount', 'Fee Currency', 'Description'],
      header_mappings: {
        date: 'Date',
        from_amount: 'From Amount',
        from_currency: 'From Currency',
        to_amount: 'To Amount',
        to_currency: 'To Currency',
        fee_amount: 'Fee Amount',
        fee_currency: 'Fee Currency',
        description: 'Description',
      },
      process: ->(mapped, raw, _) do
        # Validate/transform/skip rows
        mapped[:skip] = true if raw['Status'] == 'cancelled'
        mapped[:label] = Txn::COST if raw['Type'] == 'fee'
      end
    }
  ]
end
```

---

## For Creating New Mappers

1. **Copy the template above**
2. **Define required_headers** - what columns must exist
3. **Create header_mappings** - match CSV columns to internal fields
4. **Add process lambda** if you need to:
   - Validate data
   - Skip certain rows
   - Transform values
   - Mark fees
5. **Add grouping** if rows need to be combined:
   - Use `by_date` for time-based grouping
   - Use `by_hash` for ID-based grouping
   - Use `eligible` to filter which rows group
6. **Override methods** only if needed for complex logic:
   - `fetch_rows` for custom row transformation
   - `parse_row` for post-mapping adjustments
   - `known_quotes` for pair parsing

---

## Testing Tips

- Check `options[:file_name]` and `options[:idx]` in lambdas
- Use `mapped[:error] = "Debug: #{raw_row.inspect}"` to debug
- Call `log_error("message", data: raw_row)` for Rollbar logging
- Check `@results` for import stats
- Test with sample files before full deployment

