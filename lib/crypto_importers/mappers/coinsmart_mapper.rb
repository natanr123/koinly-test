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
            if raw['Transaction Type'] == 'Fee'
              # Trade fee
              mapped[:from_amount] = raw['Debit']
              mapped[:from_currency] = raw['Product']
              mapped[:label] = Txn::COST
            else
              # Sending side of trade
              mapped[:from_amount] = raw['Debit']
              mapped[:from_currency] = raw['Product']
            end
          end
        end
      end
    }
  ]
end
