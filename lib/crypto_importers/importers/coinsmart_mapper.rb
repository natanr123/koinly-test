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
        amount: -> {},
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
        (mapped[:skip] = true) && return if raw['']&.match(/^Total/)
        mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
        # negative amount will cause a warning when resolve_groups is running:
        # looks like a bad trade: -97.3684872975 CAD -> 0.00877108
        # But it is harmless. (same warning shown for anxpro spec)
        mapped[:amount] = -(mapped[:amount].clean_d) if raw['Debit']
      end
    },
    {
      id: 'coinsmart-transactions-plural',
      determine_date_format: true,
      required_headers: ['', 'Credits', 'Debits', 'Transaction Type', 'Reference Type', 'Product', 'Balance', 'Time Stamp'],
      header_mappings: {
        date: 'Time Stamp',
        currency: 'Product',
        amount: %w[Debits Credits],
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
        (mapped[:skip] = true) && return if raw['']&.match(/^Total/)
        mapped[:label] = Txn::COST if raw['Transaction Type'] == 'Fee'
        # negative amount will cause a warning when resolve_groups is running:
        # looks like a bad trade: -97.3684872975 CAD -> 0.00877108
        # But it is harmless. (same warning shown for anxpro spec)
        mapped[:amount] = -(mapped[:amount].clean_d) if raw['Debits']
      end
    }
  ]
end
