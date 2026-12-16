
# frozen_string_literal: true

require "spec_helper"

RSpec.describe ActiveBuddy::Analyzers::AIAnalyzer do
  let(:metadata) do
    {
      table: "dummies",
      columns: [
        { name: "email", type: "string", null: false },
        { name: "age", type: "integer", null: true },
        { name: "balance", type: "decimal", null: true }
      ]
    }
  end

  it "converts valid AI JSON into structured findings" do
    response = {
      findings: [
        {
          code: "security.email_review",
          title: "Review email handling",
          message: "Consider normalizing email addresses.",
          severity: "low",
          recommendation: "Normalize email before saving."
        }
      ]
    }.to_json
    provider = double("Ollama provider", analyze: response)
    findings = described_class.new(provider: provider).call(
      metadata: metadata
    )
    expect(findings.length).to eq(1)
    expect(findings.first.code).to eq("security.email_review")
    expect(findings.first.source).to eq(:ai)
  end

  it "rejects malformed JSON responses" do
    provider = double("Ollama provider", analyze: "not valid JSON")
    analyzer = described_class.new(provider: provider)
    expect {
      analyzer.call(metadata: metadata)
    }.to raise_error(ActiveBuddy::Error, /invalid AI analysis response/)
  end

  it "rejects findings with invalid severity" do
    response = {
      findings: [
        {
          code: "test",
          title: "Test finding",
          message: "Test message",
          severity: "unknown"
        }
      ]
    }.to_json
    provider = double("Ollama provider", analyze: response)
    analyzer = described_class.new(provider: provider)
    expect {
      analyzer.call(metadata: metadata)
    }.to raise_error(ActiveBuddy::Error, /invalid severity/)
  end

  it "rejects responses without a findings array" do
    provider = double("Ollama provider", analyze: '{"message":"hello"}')
    analyzer = described_class.new(provider: provider)
    expect {
      analyzer.call(metadata: metadata)
    }.to raise_error(ActiveBuddy::Error, /findings array/)
  end

  it "filters unsupported database index recommendations" do
    response = {
      findings: [
        {
          code: "database.email_index",
          title: "Email index",
          message: "The email column needs an index.",
          severity: "medium",
          recommendation: "Add a database index to email."
        }
      ]
    }.to_json
    provider = double("Ollama provider", analyze: response)
    findings = described_class.new(provider: provider).call(metadata: metadata)
    expect(findings).to be_empty
  end

  it "filters unsupported uniqueness recommendations" do
    response = {
      findings: [
        {
          code: "validation.email_uniqueness",
          title: "Email uniqueness validation",
          message: "Email addresses should be unique.",
          severity: "low",
          recommendation: "Add a unique constraint to the email column."
        }
      ]
    }.to_json
    provider = double("Ollama provider", analyze: response)
    findings = described_class.new(provider: provider).call(
      metadata: metadata
    )

    expect(findings).to be_empty
  end

  it "filters unsupported age presence validation recommendations" do
    response = {
      findings: [
        {
          code: "validation.age_presence",
          title: "Age presence validation",
          message: "Age should be mandatory to ensure data integrity.",
          severity: "low",
          recommendation: "Add a presence validation to the age column."
        }
      ]
    }.to_json
    provider = double("Ollama provider", analyze: response)
    findings = described_class.new(provider: provider).call(
      metadata: metadata
    )
    expect(findings).to be_empty
  end
end
