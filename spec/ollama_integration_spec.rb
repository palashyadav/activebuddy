
# frozen_string_literal: true

require "spec_helper"

class OllamaIntegrationDummy < ActiveRecord::Base
  self.table_name = "ollama_integration_dummies"
end

RSpec.describe "ActiveBuddy Ollama integration" do
  before(:all) do
    skip "Set ACTIVE_BUDDY_OLLAMA=1 to run Ollama integration tests" unless ENV["ACTIVE_BUDDY_OLLAMA"] == "1"
    ActiveRecord::Base.establish_connection(
      adapter: "sqlite3",
      database: ":memory:"
    )

    ActiveRecord::Schema.define do
      create_table :ollama_integration_dummies, force: true do |t|
        t.string :name
        t.string :email, null: false
        t.integer :age
        t.decimal :balance
        t.timestamps
      end
    end
  end

  after do
    ActiveBuddy.reset_configuration!
  end

  it "performs a real AI-powered model audit using Ollama" do
    ActiveBuddy.configure do |config|
      config.ai_enabled = true
      config.ai_provider = :ollama
      config.ai_model = "qwen2.5-coder:3b"
      config.ollama_url = "http://localhost:11434"
      config.ollama_timeout = 120
    end

    report = ActiveBuddy.analyze(OllamaIntegrationDummy).ai_audit

    expect(report.model_name).to eq("OllamaIntegrationDummy")
    expect(report.metadata[:table]).to eq("ollama_integration_dummies")
    expect(report.findings).to be_an(Array)

    puts "\n--- Real Ollama AI Audit ---"
    puts report.to_markdown
    puts "\nTotal findings: #{report.findings.length}"
    puts "AI findings: #{report.findings.count { |f| f.source == :ai }}"
  end
end
