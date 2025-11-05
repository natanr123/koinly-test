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
        amount: 'Amount',
        currency: 'Currency',
        fee_amount: 'Fees',
        fee_currency: 'Currency',
      },
      group: {
        by_date: 2,  # Group within 50ms to separate different fills
        eligible: ->(mapped, row) {
          # Filter: only group rows that are Orders
          mapped[:description]&.include?("Order")
        },
        by_hash: ->(mapped, row) {
          [row["Amount"].clean_d, row["Other Amount"].clean_d].max.round(0)
        },
        on_conflict: ->(mapped, row) {
          puts 'mmmmmmmmmmmmmmmmmmm'
          puts  mapped
          mapped
        },

      },

      process: ->(mapped, raw, _) do
        # Skip duplicate trade rows in XCM file (each trade appears twice with opposite signs)
        # if raw['Description']&.match(/Order/) && raw['Amount'].clean_d < 0
        #   mapped[:skip] = true
        # end

        # For trades, handle the "other side" of the transaction
        # if raw['Description']&.match(/Order/) && raw['Other Amount'].present?
        #   other_amount = raw['Other Amount'].clean_d
        #   mapped[:from_amount] = other_amount.abs
        #   mapped[:from_currency] = raw['Other Currency']
        # end
        # mapped
        mapped
      end
    }
  ]
end
