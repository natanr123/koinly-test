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
      # Note: Although withdrawal rows always come with a separate fee row,
      # there's no reliable way to group them. The timestamps are inconsistent:
      # - BTC withdrawal: fee is 0.005 seconds apart (same second)
      # - ADA withdrawal: fee is ~12 seconds apart
      # Therefore, withdrawal fees are kept as separate withdrawal transactions.
      group: {
        by_date: 1,
        eligible: ->(mapped, row) { row['Reference Type'] == 'Trade' },
      },
      process: ->(mapped, raw, _) do
        mapped[:skip] = true if raw['Product']&.match(/^Total/)

        case raw['Reference Type']
        when 'Deposit'
          mapped[:amount] = raw['Credit']

        when 'Withdraw'
          mapped[:amount] = -raw['Debit'].clean_d

        when 'Trade'
          if raw['Credit'].present? && raw['Credit'].clean_d > 0
            # Receiving side of trade
            mapped[:to_amount] = raw['Credit']
            mapped[:to_currency] = raw['Product']
          elsif raw['Debit'].present? && raw['Debit'].clean_d > 0
            # Sending side of trade (or fee)
            mapped[:from_amount] = raw['Debit']
            mapped[:from_currency] = raw['Product']
            mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
          end
        end
      end
    }
  ]
end
