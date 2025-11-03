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

        # Skip trades with negative Amount because each trade appears
        # twice in the CSV - once from the seller's side and once from the buyer's side.
        # We only process the buyer's side (positive Amount) to avoid duplicates.
        if raw['Description']&.match(/Order/) && amount < 0 && other_amount > 0
          mapped[:skip] = true
          return
        end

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
        # After the guard clause, we only process rows with positive Amount
        if raw['Description']&.match(/Order/)
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']
          mapped[:from_amount] = other_amount.abs
          mapped[:from_currency] = raw['Other Currency']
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
