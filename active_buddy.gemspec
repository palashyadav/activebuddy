# frozen_string_literal: true

require_relative "lib/active_buddy/version"

Gem::Specification.new do |spec|
  spec.name          = "active_buddy"
  spec.version       = ActiveBuddy::VERSION
  spec.authors       = ["Palash Yadav"]
  spec.summary       = "ActiveRecord model and database auditing for Rails"
  spec.description   = "Reviews ActiveRecord models, database structure and validations with optional local AI analysis through Ollama."
  spec.homepage = "https://github.com/palashyadav/activebuddy"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 3.3"

  spec.files = Dir["{lib,sig}/**/*", "README.md", "LICENSE.txt"]
  spec.require_paths = ["lib"]

  spec.add_dependency "activerecord", ">= 6.1"
  spec.add_development_dependency "yard", "~> 0.9"
  spec.add_development_dependency "rspec", "~> 3.0"
  spec.add_development_dependency "sqlite3"
  spec.add_development_dependency "rake", "~> 13.0"
end
