# frozen_string_literal: true

module ActiveBuddy
  class Report
    attr_reader :model_name, :findings, :metadata

    def initialize(model_name:, findings:, metadata: {})
      @model_name = model_name
      @findings = findings.freeze
      @metadata = metadata.freeze
    end

    def issues
      findings
    end

    def suggestions
      findings.filter_map(&:recommendation)
    end

    def score
      deductions = { info: 0, low: 3, medium: 8, high: 15, critical: 25 }
      [100 - findings.sum { |finding| deductions.fetch(finding.severity) }, 0].max
    end

    def to_h
      { model: model_name, score: score, findings: findings.map(&:to_h), metadata: metadata }
    end

    def to_markdown
      lines = ["# ActiveBuddy Audit", "", "**Model:** `#{model_name}`", "**Health score:** #{score}/100", ""]
      if findings.empty?
        lines << "No findings."
      else
        lines << "## Findings"
        findings.each do |finding|
          lines << "- **[#{finding.severity.to_s.upcase}] #{finding.title}** — #{finding.message}"
          lines << "  - Recommendation: #{finding.recommendation}" if finding.recommendation
        end
      end
      lines.join("\n")
    end
  end
end
