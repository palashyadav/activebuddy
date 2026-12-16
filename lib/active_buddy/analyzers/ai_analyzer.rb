
# frozen_string_literal: true

module ActiveBuddy
  module Analyzers
    class AIAnalyzer
      ALLOWED_SEVERITIES = %w[info low medium high critical].freeze
      MAX_FINDINGS = 30

      INSTRUCTIONS = <<~PROMPT.freeze
        You are a senior Ruby on Rails code quality and database design reviewer.

        Analyze the supplied ActiveRecord model metadata.

        Focus on these areas:

        1. Database schema consistency.
        2. Association and foreign key correctness.
        3. Missing or potentially incomplete validations.
        4. Data integrity and column type concerns.
        5. Security-relevant schema design concerns.
        6. Rails model design improvements supported by the metadata.

        STRICT RULES:

        - Use only facts explicitly present in the supplied metadata.
        - Never invent application behavior or business rules.
        - Never assume a column must be mandatory.
        - Never assume email addresses must be unique.
        - Never recommend indexes based only on missing indexes.
        - Never recommend indexes without explicit query evidence.
        - Do not claim N+1 queries without query evidence.
        - Do not claim security vulnerabilities without supporting evidence.
        - Check existing Rails validations before recommending new ones.
        - Do not recommend validations already present.
        - Do not recommend integer validation merely because an integer column exists.
        - Do not assume integer columns such as age require presence, minimum, or maximum validations.
        - Do not assume numeric columns must contain non-negative values.
        - Do not treat a missing validation as a confirmed problem without evidence.
        - Distinguish confirmed problems from optional improvements.
        - If a recommendation depends on unknown business rules, omit it.
        - Explain uncertainty where metadata is insufficient.
        - Never request production records, credentials, or secrets.
        - Never return executable code.
        - Return an empty findings array when no additional evidence-based findings exist.

        Return exactly one JSON object containing a `findings` array.

        Each finding must contain:
        code, title, message, severity, recommendation.

        Severity must be one of:
        info, low, medium, high, critical.

        Return only useful, evidence-based findings.
        If no additional useful findings exist, return an empty array.
      PROMPT

      def initialize(provider:)
        @provider = provider
      end

      def call(metadata:)
        response = @provider.analyze(
          metadata: metadata,
          instructions: INSTRUCTIONS
        )
        parsed = JSON.parse(response)
        unless parsed.is_a?(Hash) && parsed["findings"].is_a?(Array)
          raise Error, "AI response must contain a findings array"
        end

        parsed["findings"].first(MAX_FINDINGS).filter_map do |item|
          validate_finding!(item)
          next if unsupported_recommendation?(item, metadata)

          Finding.new(
            code: item["code"],
            title: item["title"],
            message: item["message"],
            severity: item.fetch("severity", "info"),
            recommendation: item["recommendation"],
            source: :ai
          )
        end
      rescue JSON::ParserError, KeyError, TypeError => error
        raise Error,
              "ActiveBuddy received an invalid AI analysis response: #{error.message}"
      end

      private

      def validate_finding!(item)
        unless item.is_a?(Hash)
          raise Error, "Each AI finding must be a JSON object"
        end
        %w[code title message].each do |field|
          unless item[field].is_a?(String) && !item[field].strip.empty?
            raise Error, "AI finding has an invalid or missing #{field}"
          end
        end
        severity = item.fetch("severity", "info")
        unless ALLOWED_SEVERITIES.include?(severity)
          raise Error, "AI finding has an invalid severity: #{severity}"
        end
        recommendation = item["recommendation"]
        unless recommendation.nil? || recommendation.is_a?(String)
          raise Error, "AI finding has an invalid recommendation"
        end
      end

      def unsupported_recommendation?(item, metadata)
        text = [
          item["code"],
          item["title"],
          item["message"],
          item["recommendation"]
        ].compact.join(" ").downcase

        return true if text.match?(/index|indexed|indexing|database index|db index/)
        return true if text.match?(/unique|uniqueness/)
        columns = metadata[:columns] || metadata["columns"] || []
        columns.any? do |column|
          column_name = column[:name] || column["name"]
          mentions_column = column_name &&
            text.match?(/\b#{Regexp.escape(column_name.to_s.downcase)}\b/)
          presence_recommendation = text.match?(
            /presence validation|must be mandatory|required field|should be mandatory|cannot be null/
          )
          mentions_column && presence_recommendation
        end
      end
    end
  end

  class Error < StandardError; end
end
