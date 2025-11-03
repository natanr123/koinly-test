require 'time'

class CoinsmartMapper < BaseMapper
  mappings [
    {
      id: 'coinsmart-transactions',
      required_headers: ['Credit', 'Debit', 'Transaction Type', 'Reference Type', 'Product', 'Balance', 'Time Stamp'],
    }
  ]

  def fetch_rows(header, spreadsheet)
    rows = super
    rows.each { |row| row.delete(nil) }
    rows.reject! { |row| row['Transaction Type'].to_s.strip.casecmp('Current Balance').zero? }
    rows.reject! { |row| row.values.compact.all?(&:blank?) }

    sorted = rows.sort_by { |row| sortable_time(row['Time Stamp']) }

    mapped = []
    trade_group = nil
    withdraw_group = nil

    sorted.each do |row|
      reference_type = row['Reference Type'].to_s.strip.downcase
      case reference_type
      when 'trade'
        if trade_group && trade_group_complete?(trade_group) && !fee_row?(row)
          mapped.concat(finalize_trade_group(trade_group))
          trade_group = nil
        end

        trade_group ||= initialize_trade_group
        trade_group[:rows] << row

        if fee_row?(row)
          trade_group[:fee_rows] << row
        else
          trade_group[:credit_rows] << row if positive?(row['Credit'])
          trade_group[:debit_rows] << row if positive?(row['Debit'])
        end
      when 'withdraw'
        if withdraw_group && non_fee_row?(row)
          mapped.concat(finalize_withdrawal(withdraw_group))
          withdraw_group = nil
        end

        withdraw_group ||= initialize_withdraw_group
        withdraw_group[:rows] << row

        if fee_row?(row)
          withdraw_group[:fee_rows] << row
        else
          withdraw_group[:primary] = row
        end
      when 'deposit'
        mapped.concat(build_deposit(row['Time Stamp'], [row]))
      end
    end

    mapped.concat(finalize_trade_group(trade_group)) if trade_group
    mapped.concat(finalize_withdrawal(withdraw_group)) if withdraw_group
    mapped.flatten.compact
  end

  private

  def initialize_trade_group
    { rows: [], credit_rows: [], debit_rows: [], fee_rows: [] }
  end

  def initialize_withdraw_group
    { rows: [], primary: nil, fee_rows: [] }
  end

  def trade_group_complete?(group)
    group[:credit_rows].any? && group[:debit_rows].any?
  end

  def finalize_trade_group(group)
    return [] if group.nil? || group[:rows].blank?
    timestamp = group[:rows].map { |row| row['Time Stamp'] }.compact.max
    build_trade(timestamp, group[:rows])
  end

  def finalize_withdrawal(group)
    return [] if group.nil? || group[:rows].blank?
    timestamp = group[:rows].map { |row| row['Time Stamp'] }.compact.max
    build_withdrawal(timestamp, group[:rows])
  end

  def non_fee_row?(row)
    !fee_row?(row)
  end

  def fee_row?(row)
    row['Transaction Type'].to_s.strip.casecmp('fee').zero?
  end

  def sortable_time(value)
    parsed = parse_timestamp(value)
    parsed.is_a?(Time) ? parsed : value.to_s
  end

  def build_trade(timestamp, entries)
    trade_rows = entries.reject { |row| row['Transaction Type'].to_s.strip.casecmp('fee').zero? }
    fee_rows = entries.select { |row| row['Transaction Type'].to_s.strip.casecmp('fee').zero? }

    credit_rows = trade_rows.select { |row| positive?(row['Credit']) }
    debit_rows = trade_rows.select { |row| positive?(row['Debit']) }

    to_currency = credit_rows.map { |row| row['Product'].to_s.strip.upcase }.uniq
    from_currency = debit_rows.map { |row| row['Product'].to_s.strip.upcase }.uniq

    return build_error(entries, 'missing trade legs') if to_currency.empty? || from_currency.empty?
    return build_error(entries, 'multiple trade currencies') if to_currency.size > 1 || from_currency.size > 1

    to_amount = credit_rows.sum { |row| row['Credit'].clean_d }
    from_amount = debit_rows.sum { |row| row['Debit'].clean_d }

    fee_amount, fee_currency = extract_fee(fee_rows)

    [{
      date: parse_timestamp(timestamp),
      to_amount: to_amount,
      to_currency: to_currency.first,
      from_amount: from_amount,
      from_currency: from_currency.first,
      fee_amount: fee_amount,
      fee_currency: fee_currency,
      description: entries.first['Transaction Type'],
      external_data: { rows: entries },
    }].tap { |rows| rows.each { |row| row.delete(:fee_currency) if row[:fee_amount].to_d.zero? } }
  end

  def build_withdrawal(timestamp, entries)
    primary = entries.find { |row| positive?(row['Debit']) && !row['Transaction Type'].to_s.strip.casecmp('fee').zero? }
    return [] unless primary

    fee_amount, fee_currency = extract_fee(entries.select { |row| row['Transaction Type'].to_s.strip.casecmp('fee').zero? })

    [{
      date: parse_timestamp(timestamp),
      from_amount: primary['Debit'].clean_d,
      from_currency: primary['Product'].to_s.strip.upcase,
      fee_amount: fee_amount,
      fee_currency: fee_currency,
      description: primary['Transaction Type'],
      external_data: { rows: entries },
    }].tap { |rows| rows.each { |row| row.delete(:fee_currency) if row[:fee_amount].to_d.zero? } }
  end

  def build_deposit(timestamp, entries)
    primary = entries.find { |row| positive?(row['Credit']) }
    return [] unless primary

    fee_amount, fee_currency = extract_fee(entries.select { |row| row['Transaction Type'].to_s.strip.casecmp('fee').zero? })

    [{
      date: parse_timestamp(timestamp),
      to_amount: primary['Credit'].clean_d,
      to_currency: primary['Product'].to_s.strip.upcase,
      fee_amount: fee_amount,
      fee_currency: fee_currency.presence || primary['Product'].to_s.strip.upcase,
      description: primary['Transaction Type'],
      external_data: { rows: entries },
    }].tap { |rows| rows.each { |row| row.delete(:fee_currency) if row[:fee_amount].to_d.zero? } }
  end

  def extract_fee(rows)
    fee_rows = rows.map do |row|
      amount = row['Credit'].clean_d + row['Debit'].clean_d
      amount = amount.abs
      next if amount.zero?

      [row['Product'].to_s.strip.upcase, amount]
    end.compact

    return [0.to_d, nil] if fee_rows.empty?

    currencies = fee_rows.map(&:first).uniq
    return [fee_rows.sum { |(_, amount)| amount }, currencies.first] if currencies.one?

    [0.to_d, nil]
  end

  def parse_timestamp(timestamp)
    cleaned = timestamp.to_s.strip
    return if cleaned.blank?

    Time.strptime(cleaned, '%Y/%m/%d %H:%M:%S.%L')
  rescue ArgumentError
    Time.strptime(cleaned, '%Y/%m/%d %H:%M:%S')
  rescue ArgumentError
    cleaned
  end

  def positive?(value)
    value.to_s.clean_d.positive?
  end

  def build_error(entries, message)
    [{
      error: message,
      external_data: { rows: entries },
    }]
  end

  def parse_row(_mapped_row, raw_row, _options)
    raw_row
  end
end
