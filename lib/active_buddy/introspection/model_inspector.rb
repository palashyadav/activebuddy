# frozen_string_literal: true

module ActiveBuddy
  module Introspection
    class ModelInspector
      def initialize(model_class)
        @model_class = model_class
      end

      def call
        {
          model: @model_class.name,
          table: @model_class.table_name,
          columns: columns,
          associations: associations,
          indexes: indexes,
          foreign_keys: foreign_keys,
          validations: validations
        }
      end

      private

      def columns
        @model_class.columns.map do |column|
          {
            name: column.name,
            type: column.type,
            null: column.null,
            default: column.default,
            limit: column.limit
          }
        end
      end

      def associations
        @model_class.reflect_on_all_associations.map do |reflection|
          foreign_key = reflection.foreign_key

          foreign_key_column_exists =
            @model_class.column_names.include?(foreign_key)

          foreign_key_indexed =
            @model_class.connection
              .indexes(@model_class.table_name)
              .any? do |index|
                index.columns.first == foreign_key
              end
          {
            name: reflection.name,
            macro: reflection.macro,
            class_name: reflection.class_name,
            foreign_key: foreign_key,
            foreign_key_column_exists: foreign_key_column_exists,
            foreign_key_indexed: foreign_key_indexed
          }
        end
      end

      def validations
        @model_class.validators.map do |validator|
          {
            type: validator.class.name,
            attributes: validator.attributes.map(&:to_s),
            options: sanitized_validator_options(validator.options)
          }
        end
      end

      def sanitized_validator_options(options)
        safe_options = %i[
          allow_nil
          allow_blank
          case_sensitive
          on
          minimum
          maximum
          in
          with
          without
        ]
        options.each_with_object({}) do |(key, value), result|
          next unless safe_options.include?(key)
          sanitized_value =
            case value
            when String, Numeric, TrueClass, FalseClass, NilClass
              value
            when Regexp
              value.source
            when Range
              { min: value.begin, max: value.end, exclude_end: value.exclude_end? }
            end
          result[key] = sanitized_value unless sanitized_value.nil?
        end
      end

      def indexes
        @model_class.connection.indexes(@model_class.table_name).map do |index|
          { name: index.name, columns: index.columns, unique: index.unique }
        end
      end

      def foreign_keys
        @model_class.connection.foreign_keys(@model_class.table_name).map do |foreign_key|
          {
            from_table: foreign_key.from_table,
            to_table: foreign_key.to_table,
            column: foreign_key.column,
            primary_key: foreign_key.primary_key,
            name: foreign_key.name
          }
        end
      end
    end
  end
end
