# frozen_string_literal: true

require "json"
require "active_buddy/version"
require "active_buddy/configuration"
require "active_buddy/finding"
require "active_buddy/report"
require "active_buddy/introspection/model_inspector"
require "active_buddy/analyzers/validation_analyzer"
require "active_buddy/analyzers/ai_analyzer"
require "active_buddy/providers/base"
require "active_buddy/providers/ollama"
require "active_buddy/analyzer"

module ActiveBuddy
  class << self
    def configure
      yield(configuration)
    end

    def configuration
      @configuration ||= Configuration.new
    end

    def analyze(model_class)
      Analyzer.new(model_class)
    end

    def reset_configuration!
      @configuration = Configuration.new
    end
  end
end
