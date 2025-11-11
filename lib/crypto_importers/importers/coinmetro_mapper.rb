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

        # When raw['Amount'] > 0 than we take coins from raw["Other Currency"] (which is negative)
        from_amount: 'Other Amount',
        from_currency: 'Other Currency',

        fee_amount: 'Fees',
        fee_currency: 'Currency',
      },
      process: ->(mapped, raw, _) do
        # for deposit and withdrawal we do not need custom logic because they are NOT duplicate
        return unless raw['Description']&.match(/Order/)

        # Skip duplicate trade. We only need rows where raw['Amount'] > 0
        (mapped[:skip] = true) && return if raw['Amount'].clean_d < 0
      end

    }
  ]
end
