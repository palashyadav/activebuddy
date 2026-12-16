# frozen_string_literal: true

module ActiveBuddy
  class Configuration
    attr_accessor :ai_enabled, :ai_provider, :ai_model, :ollama_url, :ollama_timeout

    def initialize
      @ai_enabled = false
      @ai_provider = :ollama
      @ai_model = "qwen2.5-coder:3b"
      @ollama_url = "http://localhost:11434"
      @ollama_timeout = 120
    end
  end
end