# frozen_string_literal: true

module ActiveBuddy
  module Providers
    class Base
      def analyze(_metadata:, _instructions:)
        raise NotImplementedError, "Provider adapters must implement #analyze"
      end
    end
  end
end
