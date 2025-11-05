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
