require 'time'

class CoinmetroMapper < BaseMapper
  mappings [
    {
      id: 'coinmetro-transactions',
      required_headers: ['Currency', 'Date', 'Description', 'Amount', 'Fees', 'Price', 'Pair', 'Other Currency', 'Other Amount'],
    }
  ]

  def fetch_rows(header, spreadsheet)
    rows = super
    rows.reject! { |row| row.values.compact.all?(&:blank?) }

    grouped = rows.group_by do |row|
      [normalize_description(row['Description']), row['Date'].to_s.strip]
    end

    grouped.flat_map do |(description, date_string), entries|
      next [] if description.blank? && entries.none? { |row| row['Amount'].clean_d.nonzero? }

      case classify(description)
      when :trade
        build_trade(date_string, description, entries)
      when :deposit
        build_deposit(date_string, description, entries)
      when :withdraw
        build_withdraw(date_string, description, entries)
      else
        build_fallback(date_string, description, entries)
      end
    end.flatten.compact
  end

  private

  def build_trade(date_string, description, entries)
    to_currency, to_amount = resolve_positive(entries)
    from_currency, from_amount = resolve_negative(entries)

    if to_currency.blank?
      other_currency, other_amount = resolve_other(entries, :positive)
      to_currency ||= other_currency
      to_amount ||= other_amount
    end

    if from_currency.blank?
      other_currency, other_amount = resolve_other(entries, :negative)
      from_currency ||= other_currency
      from_amount ||= other_amount
    end

    return build_error(entries, 'missing trade legs') if to_currency.blank? || from_currency.blank?

    fee_amount, fee_currency = extract_fee(entries)

    [{
      date: parse_datetime(date_string),
      from_amount: from_amount,
      from_currency: from_currency,
      to_amount: to_amount,
      to_currency: to_currency,
      fee_amount: fee_amount,
      fee_currency: fee_currency,
      description: description,
      external_data: { rows: entries },
    }].tap { |rows| rows.each { |row| row.delete(:fee_currency) if row[:fee_amount].to_d.zero? } }
  end

  def build_deposit(date_string, description, entries)
    aggregate_single_leg(entries, date_string, description, :deposit)
  end

  def build_withdraw(date_string, description, entries)
    aggregate_single_leg(entries, date_string, description, :withdraw)
  end

  def build_fallback(date_string, description, entries)
    aggregate_single_leg(entries, date_string, description, detect_direction(entries))
  end

  def aggregate_single_leg(entries, date_string, description, direction)
    primary = entries.max_by { |row| row['Amount'].clean_d.abs }
    return [] unless primary

    amount = primary['Amount'].clean_d
    currency = normalize_currency(primary['Currency'])

    fee_amount, fee_currency = extract_fee(entries)

    mapped = {
      date: parse_datetime(date_string),
      description: description,
      fee_amount: fee_amount,
      fee_currency: fee_currency.presence || currency,
      external_data: { rows: entries },
    }

    if direction == :withdraw || (direction.nil? && amount.negative?)
      mapped[:from_amount] = amount.abs
      mapped[:from_currency] = currency
    else
      mapped[:to_amount] = amount.abs
      mapped[:to_currency] = currency
    end

    [mapped].tap { |rows| rows.each { |row| row.delete(:fee_currency) if row[:fee_amount].to_d.zero? } }
  end

  def resolve_positive(entries)
    amounts = collect_amounts(entries) { |amount| amount.positive? }
    return [nil, nil] if amounts.empty?
    return amounts.first if amounts.one?

    [nil, nil]
  end

  def resolve_negative(entries)
    amounts = collect_amounts(entries) { |amount| amount.negative? }
    normalized = amounts.transform_values(&:abs)
    return [nil, nil] if normalized.empty?
    return normalized.first if normalized.one?

    [nil, nil]
  end

  def resolve_other(entries, desired_sign)
    map = entries.each_with_object(Hash.new(0.to_d)) do |row, memo|
      amount = row['Other Amount'].clean_d
      next if amount.zero?
      match = desired_sign == :positive ? amount.positive? : amount.negative?
      next unless match

      currency = normalize_currency(row['Other Currency'])
      next if currency.blank?

      memo[currency] += amount.abs
    end

    return [nil, nil] if map.empty?
    return map.first if map.one?

    [nil, nil]
  end

  def collect_amounts(entries)
    entries.each_with_object(Hash.new(0.to_d)) do |row, memo|
      amount = row['Amount'].clean_d
      next if amount.zero?
      next unless yield(amount)

      currency = normalize_currency(row['Currency'])
      next if currency.blank?

      memo[currency] += amount.abs
    end
  end

  def extract_fee(entries)
    fees = entries.each_with_object(Hash.new(0.to_d)) do |row, memo|
      fee = row['Fees'].clean_d
      next if fee.zero?

      currency = normalize_currency(row['Currency'])
      memo[currency] += fee.abs if currency.present?
    end

    return [0.to_d, nil] if fees.empty?
    return [fees.values.first, fees.keys.first] if fees.one?

    [fees.values.first, fees.keys.first]
  end

  def detect_direction(entries)
    positive = entries.any? { |row| row['Amount'].clean_d.positive? }
    negative = entries.any? { |row| row['Amount'].clean_d.negative? }

    return :deposit if positive && !negative
    return :withdraw if negative && !positive
  end

  def normalize_description(description)
    description.to_s.strip
  end

  def classify(description)
    normalized = description.to_s.downcase
    return :trade if normalized.start_with?('order')
    return :deposit if normalized.include?('deposit')
    return :withdraw if normalized.include?('withdraw')

    :unknown
  end

  def normalize_currency(value)
    value.to_s.strip.upcase
  end

  def parse_datetime(value)
    cleaned = value.to_s.strip
    return if cleaned.blank?

    Time.strptime(cleaned, '%Y-%m-%d %H:%M:%S.%L')
  rescue ArgumentError
    Time.strptime(cleaned, '%Y-%m-%d %H:%M:%S')
  rescue ArgumentError
    cleaned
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
