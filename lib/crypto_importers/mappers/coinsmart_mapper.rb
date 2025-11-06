class CoinsmartMapper < BaseMapper
  tag Tag::COINSMART
  mappings [
    {
      id: 'coinsmart-transactions',
      determine_date_format: true,
      required_headers: ['Credit', 'Debit', 'Transaction Type', 'Reference Type', 'Product', 'Balance', 'Time Stamp'],
      header_mappings: {
        date: 'Time Stamp',
        to_amount: 'Credit',
        from_amount: 'Debit',
        currency: 'Product',
      },
      group: {
        by_date: 1,
        eligible: ->(mapped, row) { row['Reference Type'] == 'Trade' },
      },
      process: ->(mapped, raw, _) do
        # Skip total summary rows at the end of CSV
        mapped[:skip] = true if raw['Product']&.match(/^Total/)

        # For trades, set currency on the side that has an amount (for grouping)
        if raw['Reference Type'] == 'Trade'
          mapped[mapped[:to_amount].present? ? :to_currency : :from_currency] = mapped.delete(:currency)
        else
          # For deposits/withdrawals, use amount/currency auto-conversion pattern
          mapped[:amount] = mapped.delete(:to_amount) || -mapped.delete(:from_amount).to_s.clean_d
        end

        # Mark fees so grouping can handle them (trade fees grouped, withdrawal fees separate)
        mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
      end
    }
  ]
end
