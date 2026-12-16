# frozen_string_literal: true

module ActiveBuddy
  module Analyzers
    class ValidationAnalyzer
      TEXT_LIMIT = 1_000
      EMAIL_PATTERN = /email/i
      NUMERIC_NON_NEGATIVE_PATTERN = /\A(?:price|amount|cost|total|balance|fee|quantity|count)\z/i

      def initialize(model_class)
        @model_class = model_class
      end

      def call
        column_findings = @model_class.columns.filter_map do |column|
          analyze_column(column)
        end
        column_findings + analyze_associations + analyze_foreign_key_constraints
      end

      private

      def analyze_column(column)
        return if system_column?(column.name)

        if column.name.match?(EMAIL_PATTERN)
          email_finding(column)
        elsif column.name.match?(/password/i)
          Finding.new(
            code: "validation.password_length_review",
            title: "Review password length validation",
            message: "The model has a password-like column, but no password policy can be inferred from its schema alone.",
            severity: :info,
            recommendation: "Review the authentication requirements and enforce an appropriate password policy.",
            metadata: { column: column.name }
          )
        elsif column.name.match?(NUMERIC_NON_NEGATIVE_PATTERN) && %i[integer decimal float].include?(column.type)
          Finding.new(
            code: "validation.non_negative_numeric_review",
            title: "Review non-negative numeric constraint",
            message: "`#{column.name}` looks like an amount or count, but its valid range depends on business rules.",
            severity: :low,
            recommendation: "If negative values are invalid, add a numericality validation and a database check constraint.",
            metadata: { column: column.name, type: column.type }
          )
        end
      end

      def email_finding(column)
        validators = @model_class.validators_on(column.name)

        validation_types = {
          format: validators.any? do |validator|
            validator.is_a?(ActiveModel::Validations::FormatValidator)
          end,
          presence: validators.any? do |validator|
            validator.is_a?(ActiveModel::Validations::PresenceValidator)
          end,
          uniqueness: validators.any? do |validator|
            validator.is_a?(ActiveRecord::Validations::UniquenessValidator)
          end
        }
        return if validation_types[:format]

        Finding.new(
          code: "validation.email_format_review",
          title: "Review email format validation",
          message: "`#{column.name}` appears to store an email address, but no format validator was detected.",
          severity: :low,
          recommendation: "Consider adding an appropriate email format validation. Presence and uniqueness requirements should be determined by the application's business rules.",
          metadata: {
            column: column.name,
            null: column.null,
            existing_validations: validation_types
          }
        )
      end

      def analyze_associations
        @model_class.reflect_on_all_associations.filter_map do |association|
          foreign_key = association.foreign_key
          column_exists = @model_class.column_names.include?(foreign_key)

          unless column_exists
            next Finding.new(
              code: "association.foreign_key_column_missing",
              title: "Missing association foreign key column",
              message: "The `#{foreign_key}` column for the `#{association.name}` association does not exist in the database schema.",
              severity: :high,
              recommendation: "Review the association and database schema. Add the foreign-key column if this association is required.",
              metadata: {
                association: association.name,
                foreign_key: foreign_key
              }
            )
          end

          indexed = @model_class.connection
            .indexes(@model_class.table_name)
            .any? { |index| index.columns.first == foreign_key }

          next if indexed

          Finding.new(
            code: "association.foreign_key_index_review",
            title: "Review association foreign key index",
            message: "The `#{foreign_key}` column for the `#{association.name}` association does not appear to have a supporting index.",
            severity: :info,
            recommendation: "Review the queries using this association. Consider an index if the foreign key is frequently used for filtering, joins, or lookups.",
            metadata: {
              association: association.name,
              foreign_key: foreign_key
            }
          )
        end
      end

      def system_column?(name)
        name == "id" || name.end_with?("_id", "_at")
      end

      def analyze_foreign_key_constraints
        database_foreign_keys = @model_class.connection
          .foreign_keys(@model_class.table_name)
          .map(&:column)

        @model_class.reflect_on_all_associations.filter_map do |association|
          next unless association.macro == :belongs_to
          foreign_key = association.foreign_key
          next unless @model_class.column_names.include?(foreign_key)
          next if database_foreign_keys.include?(foreign_key)
          Finding.new(
            code: "association.database_foreign_key_missing",
            title: "Review database foreign key constraint",
            message: "The `#{foreign_key}` column for the `#{association.name}` association has no database foreign-key constraint.",
            severity: :info,
            recommendation: "Consider adding a database foreign-key constraint if referential integrity should be enforced by the database.",
            metadata: {
              association: association.name,
              foreign_key: foreign_key
            }
          )
        end
      end
    end
  end
end
