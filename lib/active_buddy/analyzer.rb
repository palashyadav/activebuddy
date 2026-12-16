
# frozen_string_literal: true

require "active_record"

module ActiveBuddy
  class Analyzer
    def initialize(model_class)
      unless model_class.respond_to?(:columns) &&
             model_class.respond_to?(:reflect_on_all_associations)
        raise ArgumentError, "model_class must be an ActiveRecord model"
      end

      @model = model_class
    end

    def suggest_validations
      Analyzers::ValidationAnalyzer.new(@model).call.filter_map(&:recommendation)
    end

    def suggest_associations
      @model.reflect_on_all_associations.map do |association|
        "#{association.macro} :#{association.name}"
      end
    end

    def audit
      findings = Analyzers::ValidationAnalyzer.new(@model).call

      Report.new(
        model_name: @model.name,
        findings: findings,
        metadata: Introspection::ModelInspector.new(@model).call
      )
    end

    def ai_audit
      config = ActiveBuddy.configuration

      unless config.ai_enabled
        raise Error, "AI auditing is disabled. Set config.ai_enabled = true."
      end

      unless config.ai_provider.to_sym == :ollama
        raise Error, "Unsupported AI provider: #{config.ai_provider}"
      end

      provider = Providers::Ollama.new(
        model: config.ai_model,
        url: config.ollama_url,
        timeout: config.ollama_timeout
      )

      metadata = Introspection::ModelInspector.new(@model).call

      ai_findings = Analyzers::AIAnalyzer.new(provider: provider).call(
        metadata: metadata
      )

      static_findings = Analyzers::ValidationAnalyzer.new(@model).call

      Report.new(
        model_name: @model.name,
        findings: deduplicate_findings(static_findings + ai_findings),
        metadata: metadata
      )
    end

    def deduplicate_findings(findings)
      findings_by_code = {}
      findings.each do |finding|
        existing = findings_by_code[finding.code]

        if existing.nil? || (existing.source == :ai && finding.source != :ai)
          findings_by_code[finding.code] = finding
        end
      end

      findings_by_code.values
    end

    def quick_audit
      audit.to_markdown
    end
  end
end
