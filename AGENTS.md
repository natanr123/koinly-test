# Repository Guidelines

## Project Structure & Module Organization
Application code lives in `lib/`, with CSV import logic under `lib/crypto_importers/mappers`. Shared setup, adapters, and domain utilities sit alongside the mapper classes. Specs reside in `spec/`, with import flows defined in `spec/integration/api/csv_imports_spec.rb` and shared behaviour in `spec/shared/`. Test fixtures are located in `spec/fixtures/files`, while generated snapshots land in `spec/fixtures/snapshots/csv_imports`. Thor templates and generators are available in `templates/` and `new_importer.thor`.

## Build, Test, and Development Commands
Run `bundle install` to install dependencies using the Ruby version in `.ruby-version`. Execute the full suite with `bundle exec rspec`. Focus on the CSV importer suite via `bundle exec rspec spec/integration/api/csv_imports_spec.rb`. When diagnosing data issues, append `DUMP=1` to the command to regenerate artifacts in `dump/`. Scaffold a new API importer with `thor new_importer binance_exchange api_key api_secret`, then adapt the generated files.

## Coding Style & Naming Conventions
Follow idiomatic Ruby style: two-space indentation, trailing commas avoided on the final element, and guard clauses for simple validations. Classes and modules use `CamelCase`, while methods, files, and mapper IDs use `snake_case`. Keep mapper definitions declarative—group mappings in arrays, align headers, and document non-obvious transforms with brief inline comments. Prefer extracting shared logic into helper methods in `BaseMapper` derivatives rather than duplicating snippets.

## Testing Guidelines
RSpec is the sole test framework; add new examples under `spec/integration/api/csv_imports_spec.rb` using `it_behaves_like "csv import"`. Store fixtures in `spec/fixtures/files` and keep filenames descriptive (e.g., `exchange_trades_2021.csv`). Snapshot updates in `spec/fixtures/snapshots/csv_imports` must be reviewed to confirm balances and sample transactions are accurate. Aim to cover both happy paths and failure conditions; stub external HTTP calls with VCR or WebMock when extending API importers.

## Commit & Pull Request Guidelines
Git history favors short, imperative commit messages (e.g., `Add binance mapper`). Group related mapper, fixture, and spec changes together, and note any regenerated snapshots in the body. Pull requests should outline the imported exchange or scenario, reference relevant tickets, and list verification steps (`bundle exec rspec`, dump inspection, manual review). Include screenshots or pasted diffs when snapshot changes are extensive so reviewers can scan the balance impacts quickly.

## Security & Operational Notes
Never commit real customer data; sanitize all CSV fixtures. The `dump/` directory is intended for local debugging and should stay out of version control. Environment secrets for API importers belong in local `.env` files or the process environment—avoid hardcoding credentials in specs or templates. Clean up transient logs under `log/` before sharing diagnostic bundles.
