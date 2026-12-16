# ActiveBuddy

ActiveBuddy is a Ruby gem that helps Rails developers review their ActiveRecord models and database structure.

It runs a set of built-in checks against model metadata and can optionally use a local AI model to provide additional suggestions. The goal is to make it easier to spot possible issues with validations, associations, foreign keys and database design.

## Features

- Inspect ActiveRecord model columns, data types and null constraints.
- Check model associations and their foreign keys.
- Detect missing foreign key columns and database constraints.
- Identify association foreign keys that do not have indexes.
- Review existing Rails validations.
- Generate structured findings with severity levels and recommendations.
- Generate audit reports in Markdown or Ruby hash format.
- Optional AI-powered analysis using Ollama.
- Run regular audits without an AI model or API key.
- Analyze model metadata without reading application records.

## Requirements

- Ruby 3.3 or later
- ActiveRecord 6.1 or later
- Ollama (optional, for AI-powered analysis)

## Installation

Add ActiveBuddy to your Gemfile:

```ruby
gem "active_buddy"
```

Then run:

```bash
bundle install
```

## Basic usage

Require the gem and run an audit on an ActiveRecord model:

```ruby
require "active_buddy"

report = ActiveBuddy.analyze(User).audit

puts report.to_markdown
```

You can also access the health score and structured report:

```ruby
puts report.score

puts report.to_h
```

The regular audit uses built-in checks and does not require an AI model.

## AI-powered analysis with Ollama

ActiveBuddy supports optional AI analysis through Ollama. The model runs locally, so you do not need an external AI API key.

First, install Ollama from:

https://ollama.com/

Pull the model:

```bash
ollama pull qwen2.5-coder:3b
```

Make sure the Ollama service is running:

```bash
ollama serve
```

If Ollama is already running as a background service, you do not need to start it again.

Enable AI analysis in your Rails application:

```ruby
ActiveBuddy.configure do |config|
  config.ai_enabled = true
  config.ai_provider = :ollama
  config.ai_model = "qwen2.5-coder:3b"
  config.ollama_url = "http://localhost:11434"
  config.ollama_timeout = 120
end

report = ActiveBuddy.analyze(User).ai_audit

puts report.to_markdown
```

AI analysis is optional. If it is disabled, ActiveBuddy continues to run its built-in checks.

## Configuration

| Setting | Default | Description |
|---|---|---|
| `ai_enabled` | `false` | Enables or disables AI analysis |
| `ai_provider` | `:ollama` | AI provider |
| `ai_model` | `"qwen2.5-coder:3b"` | Ollama model name |
| `ollama_url` | `"http://localhost:11434"` | Ollama server URL |
| `ollama_timeout` | `120` | Request timeout in seconds |

## How it works

ActiveBuddy inspects ActiveRecord model metadata, including:

- Database columns and their types
- Null constraints and default values
- Model associations
- Foreign keys and database indexes
- Existing Rails validations

The built-in analyzers use this information to generate findings.

When AI analysis is enabled, ActiveBuddy sends the available model metadata to the configured provider and processes the returned suggestions.

AI findings are validated before being included in the report. Some recommendations are filtered when they cannot be supported by the available metadata.

## Privacy

ActiveBuddy does not read application model records as part of its audit.

For AI-powered analysis, model metadata is sent to the local Ollama server. No external AI API is required by the Ollama provider.

Avoid putting credentials, secrets or sensitive information in model or schema metadata.

## Development

Clone the repository and install the dependencies:

```bash
bundle install
```

Run the test suite:

```bash
bundle exec rspec spec/
```

The Ollama integration test is skipped by default.

To run it explicitly:

```bash
ACTIVE_BUDDY_OLLAMA=1 bundle exec rspec spec/ollama_integration_spec.rb
```

Make sure Ollama is running and the configured model has been downloaded before running the integration test.

## Current limitations

- AI recommendations depend on the model being used and may not always be correct.
- Model metadata alone cannot establish application-specific business rules.
- AI-generated suggestions should be reviewed before making changes.
- Query-dependent issues such as N+1 queries cannot be reliably identified from schema metadata alone.
- The health score is a heuristic and should not be treated as a formal measure of application quality.

ActiveBuddy does not automatically modify application code or database schemas.
