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

        # Skip trades with negative Amount to handle duplicate rows in coinmetro-xcm.csv.
        # XCM file: Each trade appears twice (seller + buyer sides). One row has negative
        # Amount with positive Other Amount, the other has positive Amount with negative
        # Other Amount. We only process the buyer's side (positive Amount) to avoid duplicates.
        # QNT file: All trades have positive Amount, so this guard clause never triggers.
        # When the same Order ID appears multiple times in QNT, those are partial fills, not duplicates.
        # Note: We use skip instead of grouping by Order ID because both rows in XCM contain
        # the full trade information. Grouping would sum amounts incorrectly and lose fee information.
        if raw['Description']&.match(/Order/) && amount < 0 && other_amount > 0
          mapped[:skip] = true

        # Handle deposits
        elsif raw['Description']&.match(/Deposit/)
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']
          mapped[:fee_amount] = fees if fees > 0
          mapped[:fee_currency] = raw['Currency'] if fees > 0

        # Handle TGE (Token Generation Event)
        elsif raw['Description']&.match(/TGE/)
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']

        # Handle trades (Orders)
        # After the guard clause, we only process rows with positive Amount
        elsif raw['Description']&.match(/Order/)
          mapped[:to_amount] = amount
          mapped[:to_currency] = raw['Currency']
          mapped[:from_amount] = other_amount.abs
          mapped[:from_currency] = raw['Other Currency']
          mapped[:fee_amount] = fees if fees > 0
          mapped[:fee_currency] = raw['Currency'] if fees > 0
        end
      end
    }
  ]
end
