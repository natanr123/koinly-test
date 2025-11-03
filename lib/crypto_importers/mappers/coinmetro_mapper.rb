class CoinmetroMapper < BaseMapper
  tag Tag::COINMETRO
  mappings [
    {
      id: 'coinmetro-transactions',
      determine_date_format: true,
      required_headers: ['Currency', 'Date', 'Description', 'Amount', 'Fees', 'Price', 'Pair', 'Other Currency', 'Other Amount'],
      optional_headers: ['IBAN', 'Transaction Hash', 'Additional Info'],
      header_mappings: {
        date: 'Date',
        description: 'Description',
      },
      process: ->(mapped, raw, _) do
        amount = raw['Amount'].clean_d
        fees = raw['Fees'].clean_d.abs
        other_amount = raw['Other Amount'].clean_d

        # Handle deposits
        if raw['Description']&.match(/Deposit/)
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']
          mapped[:fee_amount] = fees if fees > 0
          mapped[:fee_currency] = raw['Currency'] if fees > 0
          return
        end

        # Handle TGE (Token Generation Event)
        if raw['Description']&.match(/TGE/)
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']
          return
        end

        # Handle trades (Orders)
        if raw['Description']&.match(/Order/)
          # Skip duplicate row in xcm file (negative Amount with positive Other Amount)
          if amount < 0 && other_amount > 0
            mapped[:skip] = true
            return
          end

          # Map trade (works for both xcm single row and qnt file)
          if amount > 0
            mapped[:to_amount] = amount
            mapped[:to_currency] = raw['Currency']
            mapped[:from_amount] = other_amount.abs
            mapped[:from_currency] = raw['Other Currency']
          else
            # Both negative (edge case)
            mapped[:from_amount] = amount.abs
            mapped[:from_currency] = raw['Currency']
            mapped[:to_amount] = other_amount.abs
            mapped[:to_currency] = raw['Other Currency']
          end

          mapped[:fee_amount] = fees if fees > 0
          mapped[:fee_currency] = raw['Currency'] if fees > 0
          return
        end

        # Unknown transaction type - treat as deposit/withdrawal based on sign
        if amount > 0
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']
        else
          mapped[:from_amount] = amount.abs
          mapped[:from_currency] = raw['Currency']
        end
      end
    }
  ]
end
