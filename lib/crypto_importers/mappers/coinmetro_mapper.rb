class CoinmetroMapper < BaseMapper
  tag Tag::COINMETRO
  mappings [
    {
      id: 'coinmetro-transactions',
      determine_date_format: true,
      required_headers: ['Currency', 'Date', 'Description', 'Amount', 'Fees', 'Price', 'Pair', 'Other Currency', 'Other Amount'],
      optional_headers: ['IBAN', 'Transaction Hash', 'Additional Info'],
      # row_defaults: {
      #   pair: 'EUR/XMR',
      # },
      header_mappings: {
        date: 'Date',
        description: 'Description',
        pair: 'Pair',
        amount: 'Amount',
        unit_price: 'Price',
        # from_amount: 'Amount',
        # from_currency: 'Currency',
        #
        # to_amount: 'Other Amount',
        # to_currency: 'Other Currency',
        #
        # fee_amount: 'Fees',
        # fee_currency: 'Currency',
        # currency: 'Currency',

      },
      # group: {
        # by_date: 2,  # Group within 50ms to separate different fills
        # eligible: ->(mapped, row) {
        #   Filter: only group rows that are Orders
          # mapped[:description]&.include?("Order")
        # },
        # by_hash: ->(mapped, row) {
        #   [row["Amount"].clean_d, row["Other Amount"].clean_d].max.round(0)
        # },
        # on_conflict: ->(mapped, row) {
        #   puts 'mmmmmmmmmmmmmmmmmmm'
        #   puts  mapped
        #   mapped
        # },

      # },

      process: ->(mapped, raw, _) do
        puts "mappedmappedmappedmapped"
        puts mapped

        if raw["Currency"] == 'EUR'
          mapped[:skip] = true
          return
        end
        #
        if mapped[:amount].clean_d < 0
          mapped[:type] = 'sell'
        else
          mapped[:type] = 'buy'
        end

        # if mapped[:to_currency] == 'XMR'
        #   mapped[:skip] = true
        #   return
        # end
        # mapped[:type] = mapped[:amount].clean_d < 0 ? 'sell' : 'buy'

        # mapped[:type] = "buy"
        # if mapped[:from_currency] == 'EUR'
        #   mapped[:skip] = true
        #   return
        # end
        # if mapped[:from_amount].clean_d < 0
        #   mapped[:skip] = true
        # end



        # amount = raw['Amount'].clean_d
        # fees = raw['Fees'].clean_d.abs
        # other_amount = raw['Other Amount'].clean_d


        # if raw['Description']&.match(/Order/) && amount < 0 && other_amount > 0
        #   mapped[:skip] = true
        # end

        # mapped[:type] = raw["Other Currency"] == "XCM" && other_amount < 0 ? "sell" : "buy"
        # mapped[:type] = "buy"

        # if raw['Amount'].clean_d < 0
        #   puts '33333333333333333333333333333'
        # end
        # mapped[:from_amount] = [raw['Amount'].clean_d, raw['Other Amount'].clean_d].min
        # mapped[:to_amount] = [raw['Amount'].clean_d, raw['Other Amount'].clean_d].max
        # mapped[:from_currency] = raw['Amount'].clean_d < 0 ? -raw['Currency'].clean_d : raw['Other Currency'].clean_d
        # mapped[:to_currency] = raw['Amount'].clean_d < 0 ? -raw['Other Currency'].clean_d : raw['Currency'].clean_d
        # puts 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'

        # mapped[:from_amount] = raw[:]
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
