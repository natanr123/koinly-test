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

        to_amount: 'Amount',
        to_currency: 'Currency',

        from_amount: 'Other Amount',
        from_currency: 'Other Currency',

        fee_amount: 'Fees',
        fee_currency: 'Currency',
      },
      process: ->(mapped, raw, _) do
        # for deposit and withdraw we do not need custom logic
        return unless raw['Description']&.match(/Order/)

        # Skip duplicate trade rows in XCM file (each trade appears twice with opposite signs)
        (mapped[:skip] = true) && return if raw['Amount'].clean_d < 0



        # # For trades, handle the "other side" of the transaction
        # other_amount = raw['Other Amount'].clean_d
        # mapped[:from_amount] = other_amount.abs
        # mapped[:from_currency] = raw['Other Currency']
      end
    }
  ]
end
