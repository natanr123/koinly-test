class CoinsmartMapper < BaseMapper
  tag Tag::COINSMART
  mappings [
             {
               id: 'coinsmart-transactions',
               determine_date_format: true,
               required_headers: ['Credit', 'Debit', 'Transaction Type', 'Reference Type', 'Product', 'Balance', 'Time Stamp'],
               header_mappings: {
                 date: 'Time Stamp',
                 # from_currency: 'Product',
                 # to_currency: 'Product',
                 currency: 'Product',
                 amount: ['Debit', 'Credit'],
                 # from_amount: 'Debit',
                 # to_amount: 'Credit',
               },
               # Note: Withdrawal rows always come with a separate fee row in the provided CSV.
               # However, it is ambiguous whether the fee for withdrawal should be in the same transaction.
               # Also, it has hard to do it reliably due to inconsistent timestamps (0.005s to 12s apart).
               # So withdrawal fees are kept as separate withdrawal transactions with a Txn::COST label.
               group: {
                 by_date: 1,
                 eligible: ->(mapped, row) { row['Reference Type'] == 'Trade' },
               },
               process: ->(mapped, raw, _) do
                 (mapped[:skip] = true) && return if raw['Product']&.match(/^Total/)
                 # (mapped[:skip] = true) if raw['Reference Type'] == 'Trade'

                 puts 'rawrawrawrawrawraw'
                 puts raw
                 if raw['Debit']
                   mapped[:amount] = -(mapped[:amount].clean_d)
                 end

                 if raw['Reference Type'] == 'Trade'
                   mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
                 end

                 if raw['Reference Type'] == 'Withdraw'
                   mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
                 end

                 # case raw['Reference Type']
                 # when 'Deposit'
                 #   mapped[:amount] = raw['Credit']
                 #
                 # when 'Withdraw'
                 #   mapped[:amount] = -raw['Debit'].clean_d
                 #   # Label withdrawal fees so users can identify them (won't group, just labels them)
                 #   mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
                 #
                 # when 'Trade'
                 #   if raw['Credit'].present? && raw['Credit'].clean_d > 0
                 #     # Receiving side of trade
                 #     mapped[:to_amount] = raw['Credit']
                 #     mapped[:to_currency] = raw['Product']
                 #   elsif raw['Debit'].present? && raw['Debit'].clean_d > 0
                 #     # Sending side of trade (or fee)
                 #     mapped[:from_amount] = raw['Debit']
                 #     mapped[:from_currency] = raw['Product']
                 #     # Label trade fees with Txn::COST so resolve_groups merges them into the trade
                 #     mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
                 #   end
                 # end
               end
             }
           ]
end
