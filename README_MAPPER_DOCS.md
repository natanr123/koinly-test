# BaseMapper Documentation Index

This directory contains comprehensive documentation of the BaseMapper DSL extracted from the codebase.

## Files

### 1. ANALYSIS_SUMMARY.md
**Start here** for an overview of what was analyzed and key findings.
- Summary of all documents
- DSL options hierarchy
- Key patterns discovered
- Quick start template
- Tips for creating new mappers

### 2. BASE_MAPPER_QUICK_REFERENCE.md
**Quick lookup guide** - use when you remember what you're looking for.
- Essential DSL options
- Common grouping patterns
- File matching options
- Override method signatures
- Header mapping field types
- Result tracking

### 3. BASE_MAPPER_DSL_ANALYSIS.md
**Comprehensive reference** - complete technical documentation.
- All DSL options with detailed explanations
- Header validation & processing
- Date/format handling
- Grouping & consolidation
- File matching & confidence scoring
- Instance methods
- Special fields & conventions
- Validation flow
- Usage patterns

### 4. BASE_MAPPER_EXAMPLES.md
**Real-world code examples** - see how it's done in practice.
- DefaultMapper (simple CSV + processing)
- CoinsmartMapper (grouping + processing)
- AbraMapper (dynamic headers + grouping)
- KrakenMapper (complex multi-row merging)
- ZelcoreMapper (file validation)
- CoinmetroMapper (conditional transformation)
- Pattern summary
- Best practices & pitfalls

## How to Use These Docs

### I want to create a new mapper...
1. Read ANALYSIS_SUMMARY.md "Quick Start Template"
2. Look at BASE_MAPPER_QUICK_REFERENCE.md for options
3. Check BASE_MAPPER_EXAMPLES.md for a similar mapper pattern
4. Refer to BASE_MAPPER_DSL_ANALYSIS.md for detailed explanations

### I need to understand how grouping works...
1. Quick overview: ANALYSIS_SUMMARY.md "Grouping Pattern" section
2. Examples: BASE_MAPPER_EXAMPLES.md "CoinsmartMapper" or "AbraMapper"
3. Details: BASE_MAPPER_DSL_ANALYSIS.md section "F. Grouping/Multi-Row Consolidation"

### I'm stuck on a specific option...
1. Check BASE_MAPPER_QUICK_REFERENCE.md first (fastest)
2. If not there, use BASE_MAPPER_DSL_ANALYSIS.md (most detailed)
3. Look for example usage in BASE_MAPPER_EXAMPLES.md

### I want to understand the whole flow...
1. Read ANALYSIS_SUMMARY.md completely
2. Read BASE_MAPPER_DSL_ANALYSIS.md section "4. VALIDATION FLOW"
3. Study real examples in BASE_MAPPER_EXAMPLES.md

## Source Code Analyzed

All analysis was done by reading these mapper files:

- `/lib/crypto_importers/mappers/base_mapper.rb` (577 lines) - The base class
- `/lib/crypto_importers/mappers/default_mapper.rb` - Simple mapper
- `/lib/crypto_importers/mappers/kraken_mapper.rb` - Complex mapper
- `/lib/crypto_importers/mappers/coinmetro_mapper.rb` - Conditional processing
- `/lib/crypto_importers/mappers/anxpro_mapper.rb` - Custom fetching
- `/lib/crypto_importers/mappers/abra_mapper.rb` - Dynamic detection + grouping
- `/lib/crypto_importers/mappers/coinsmart_mapper.rb` - Time-based grouping
- `/lib/crypto_importers/mappers/zelcore_mapper.rb` - File validation

## Key Sections by Document

### ANALYSIS_SUMMARY.md
- DSL Options Hierarchy
- Grouping Pattern
- Override Methods
- Processing Flow
- Row Control Patterns
- Patterns Found in Mappers
- Header Mapping Fields
- Quick Start Template
- For Creating New Mappers
- Testing Tips

### BASE_MAPPER_QUICK_REFERENCE.md
- Essential DSL Options
- Grouping/Consolidation
- File Matching
- Override Methods
- Header Mapping Fields
- Special Patterns
- Class Setup
- Results Tracking
- Common Mapper Examples

### BASE_MAPPER_DSL_ANALYSIS.md
1. CLASS-LEVEL DSL OPTIONS
   - Core Identification & Metadata
   - Header Validation & Processing
   - Row Defaults & Processing
   - File Matching (Confidence Scoring)
   - Date & Format Handling
   - Grouping/Multi-Row Consolidation
   - Special Service Handling
   - Price/Pair Information
   - Error Handling
2. INSTANCE METHODS THAT CAN BE OVERRIDDEN
   - Custom Row Fetching
   - Known Quotes
3. RESULT TRACKING
4. VALIDATION FLOW
5. SPECIAL FIELDS & CONVENTIONS
6. USAGE PATTERNS FROM MAPPERS
7. IMPORTANT NOTES

### BASE_MAPPER_EXAMPLES.md
1. DefaultMapper - Simple CSV with Processing
2. CoinsmartMapper - Grouping with Processing
3. AbraMapper - Dynamic Headers & Grouping
4. KrakenMapper - Complex Multi-Row Merging
5. ZelcoreMapper - File Validation
6. CoinmetroMapper - Conditional Processing
- Pattern Summary (5 patterns)
- Common Pitfalls & Best Practices
- Testing & Debugging

## Quick Facts

**Required for any mapping:**
- `id` - Unique identifier
- `required_headers` - Must exist in file

**Most commonly used:**
- `header_mappings` - Map CSV columns to internal fields
- `process` - Lambda to transform/validate rows
- `downcase_headers` - Flexible header matching
- `determine_date_format` - Auto-detect dates

**For complex cases:**
- `group` - Consolidate multi-row transactions
- `fetch_rows` override - Custom row transformation
- `parse_row` override - Post-mapping adjustments

## Mapper Patterns

1. **Simple CSV** - DefaultMapper
   - Basic mappings, minimal config

2. **Custom Fetching** - KrakenMapper
   - Override fetch_rows for complex merging

3. **Dynamic Detection** - AbraMapper, ZelcoreMapper
   - Detect headers/format dynamically

4. **Grouping** - CoinsmartMapper, AbraMapper
   - Consolidate multi-row transactions

5. **Conditional Transformation** - CoinmetroMapper
   - Complex process logic

## Contact & Questions

These docs were generated by analyzing the BaseMapper class and all existing mapper implementations. They represent the complete DSL interface as of the analysis date.

For the actual implementation details, refer to the source files in `/lib/crypto_importers/mappers/`.
