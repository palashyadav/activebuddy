# frozen_string_literal: true

require "active_record"
require "active_buddy"

class User < ActiveRecord::Base
  self.table_name = "users"
end

class Dummy < ActiveRecord::Base
  self.table_name = "dummies"
  belongs_to :user, optional: true
  validates :email, presence: true
end

class ValidatedEmailDummy < ActiveRecord::Base
  self.table_name = "dummies"
  validates :email,
            presence: true,
            format: { with: URI::MailTo::EMAIL_REGEXP },
            uniqueness: true
end

class UnindexedDummy < ActiveRecord::Base
  self.table_name = "unindexed_dummies"
  belongs_to :user, optional: true
end

class MissingForeignKeyDummy < ActiveRecord::Base
  self.table_name = "missing_foreign_key_dummies"
  belongs_to :user, optional: true
end

RSpec.describe ActiveBuddy::Analyzer do
  before(:all) do
    ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
    ActiveRecord::Schema.define do
      create_table :users, force: true do |t|
        t.string :name
        t.timestamps
      end
      create_table :dummies, force: true do |t|
        t.string :email, null: false
        t.string :name
        t.integer :user_id
        t.string :phone
        t.text :bio
        t.integer :age
        t.decimal :price
        t.string :password
        t.timestamps
      end
      add_index :dummies, :user_id
      add_foreign_key :dummies, :users, column: :user_id
      create_table :unindexed_dummies, force: true do |t|
        t.integer :user_id
      end
      create_table :missing_foreign_key_dummies, force: true do |t|
        t.string :name
      end
    end
  end

  it "returns structured findings for model columns" do
    report = described_class.new(Dummy).audit

    expect(report.model_name).to eq("Dummy")
    expect(report.findings).not_to be_empty
    expect(report.findings.map(&:code)).to include("validation.email_format_review")
  end

  it "does not automatically assume email uniqueness" do
    report = described_class.new(Dummy).audit

    expect(report.findings.map(&:recommendation).join).not_to include("validates :email, uniqueness: true")
  end

  it "includes schema metadata without reading model records" do
    metadata = ActiveBuddy::Introspection::ModelInspector.new(Dummy).call

    expect(metadata[:columns].map { |column| column[:name] }).to include("email", "price")
    expect(metadata[:table]).to eq("dummies")
  end

  it "renders a markdown report" do
    expect(described_class.new(Dummy).quick_audit).to include("ActiveBuddy Audit", "Dummy")
  end

  it "inspects association foreign keys and indexes" do
    metadata = ActiveBuddy::Introspection::ModelInspector.new(Dummy).call

    association = metadata[:associations].find do |item|
      item[:name] == :user
    end

    expect(association[:foreign_key]).to eq("user_id")
    expect(association[:foreign_key_column_exists]).to be true
    expect(association[:foreign_key_indexed]).to be true
  end

  it "detects when an association foreign key has no index" do
    metadata = ActiveBuddy::Introspection::ModelInspector.new(
      UnindexedDummy
    ).call

    association = metadata[:associations].find do |item|
      item[:name] == :user
    end

    expect(association[:foreign_key_column_exists]).to be true
    expect(association[:foreign_key_indexed]).to be false
  end

  it "reports an association foreign key that has no index" do
    report = described_class.new(UnindexedDummy).audit

    finding = report.findings.find do |item|
      item.code == "association.foreign_key_index_review"
    end
    expect(finding).not_to be_nil
    expect(finding.severity).to eq(:info)
    expect(finding.metadata[:foreign_key]).to eq("user_id")
  end

  it "reports a missing association foreign key column" do
    report = described_class.new(MissingForeignKeyDummy).audit

    finding = report.findings.find do |item|
      item.code == "association.foreign_key_column_missing"
    end

    expect(finding).not_to be_nil
    expect(finding.severity).to eq(:high)
    expect(finding.metadata[:foreign_key]).to eq("user_id")
  end

  it "inspects database foreign key constraints" do
    metadata = ActiveBuddy::Introspection::ModelInspector.new(Dummy).call

    foreign_key = metadata[:foreign_keys].find do |item|
      item[:column] == "user_id"
    end

    expect(foreign_key).not_to be_nil
    expect(foreign_key[:from_table]).to eq("dummies")
    expect(foreign_key[:to_table]).to eq("users")
    expect(foreign_key[:primary_key]).to eq("id")
  end

  it "reports a missing database foreign key constraint" do
    report = described_class.new(UnindexedDummy).audit
    finding = report.findings.find do |item|
      item.code == "association.database_foreign_key_missing"
    end
    expect(finding).not_to be_nil
    expect(finding.severity).to eq(:info)
    expect(finding.metadata[:foreign_key]).to eq("user_id")
  end

  it "inspects existing Rails model validations" do
    metadata = ActiveBuddy::Introspection::ModelInspector.new(
      ValidatedEmailDummy
    ).call

    email_validations = metadata[:validations].select do |item|
      item[:attributes].include?("email")
    end

    validation_types = email_validations.map { |item| item[:type] }

    expect(validation_types.any? { |type| type.include?("PresenceValidator") }).to be true
    expect(validation_types.any? { |type| type.include?("FormatValidator") }).to be true
    expect(validation_types.any? { |type| type.include?("UniquenessValidator") }).to be true
  end

  it "does not recommend email format validation when one already exists" do
    report = described_class.new(ValidatedEmailDummy).audit

    expect(report.findings.map(&:code)).not_to include(
      "validation.email_format_review"
    )
  end
end

RSpec.describe ActiveBuddy::Report do
  it "calculates a bounded score" do
    finding = ActiveBuddy::Finding.new(code: "test", title: "Issue", message: "Example", severity: :high)
    report = described_class.new(model_name: "Example", findings: [finding])

    expect(report.score).to eq(85)
  end
end
