# frozen_string_literal: true

module ActiveBuddy
  class Finding
    SEVERITIES = %i[info low medium high critical].freeze

    attr_reader :code, :title, :message, :severity, :recommendation, :source, :metadata

    def initialize(code:, title:, message:, severity: :info, recommendation: nil, source: :rule, metadata: {})
      @code = code.to_s
      @title = title.to_s
      @message = message.to_s
      @severity = severity.to_sym
      raise ArgumentError, "Unknown severity: #{@severity}" unless SEVERITIES.include?(@severity)

      @recommendation = recommendation
      @source = source.to_sym
      @metadata = metadata || {}
    end

    def to_h
      {
        code: code,
        title: title,
        message: message,
        severity: severity,
        recommendation: recommendation,
        source: source,
        metadata: metadata
      }
    end
  end
end
