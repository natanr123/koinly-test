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

        if raw['Description']&.match(/Deposit/)
          # Deposit transaction
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']
          if fees > 0
            mapped[:fee_amount] = fees
            mapped[:fee_currency] = raw['Currency']
          end
        elsif raw['Description']&.match(/Order/)
          # Trade transaction
          if amount > 0
            # Buying Currency with Other Currency
            mapped[:to_amount] = amount
            mapped[:to_currency] = raw['Currency']
            mapped[:from_amount] = other_amount.abs
            mapped[:from_currency] = raw['Other Currency']
            if fees > 0
              mapped[:fee_amount] = fees
              mapped[:fee_currency] = raw['Currency']
            end
          else
            # Selling Currency for Other Currency
            # Skip this row if we have both sides (xcm file), use only the positive Amount row
            mapped[:skip] = true if other_amount > 0

            # If this is the only row (qnt file where Other Amount is negative)
            if other_amount < 0
              mapped[:from_amount] = amount.abs
              mapped[:from_currency] = raw['Currency']
              mapped[:to_amount] = other_amount.abs
              mapped[:to_currency] = raw['Other Currency']
              if fees > 0
                mapped[:fee_amount] = fees
                mapped[:fee_currency] = raw['Currency']
              end
            end
          end
        elsif raw['Description']&.match(/TGE|Airdrop/)
          # Token generation event or airdrop - treat as deposit
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']
        else
          # Unknown transaction type - treat as deposit/withdrawal
          if amount > 0
            mapped[:to_amount] = amount
            mapped[:to_currency] = raw['Currency']
          else
            mapped[:from_amount] = amount.abs
            mapped[:from_currency] = raw['Currency']
          end
        end
      end
    }
  ]
end
