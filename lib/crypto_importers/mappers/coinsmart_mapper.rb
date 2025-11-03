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
        puts '------------------------------------------'
        puts 'rawrawrawrawraw'
        puts raw
        puts 'mappedmappedmappedmappedmapped'
        puts mapped


        # Skip total/summary rows
        mapped[:skip] = true if raw['Product']&.match(/^Total/)

        # Handle Credit (incoming)
        if raw['Credit'].present? && raw['Credit'].clean_d > 0
          if raw['Reference Type'] == 'Trade'
            mapped[:to_amount] = raw['Credit']
            mapped[:to_currency] = raw['Product']
          else
            # Deposit
            mapped[:amount] = raw['Credit']
          end
        end

        # Handle Debit (outgoing)
        if raw['Debit'].present? && raw['Debit'].clean_d > 0
          if raw['Transaction Type'] == 'Fee'
            if raw['Reference Type'] == 'Trade'
              # Trade fee - mark as fee transaction for grouping
              mapped[:from_amount] = raw['Debit']
              mapped[:from_currency] = raw['Product']
              mapped[:label] = Txn::COST
            else
              # Withdrawal fee - will be added to withdrawal amount
              mapped[:amount] = -raw['Debit'].clean_d
            end
          elsif raw['Reference Type'] == 'Trade'
            # Trade - sending currency
            mapped[:from_amount] = raw['Debit']
            mapped[:from_currency] = raw['Product']
          else
            # Withdrawal
            mapped[:amount] = -raw['Debit'].clean_d
          end
        end
      end
    }
  ]
end
