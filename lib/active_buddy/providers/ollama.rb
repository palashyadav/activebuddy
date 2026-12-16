
# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module ActiveBuddy
  module Providers
    class Ollama < Base
      def initialize(model:, url: "http://localhost:11434", timeout: 120)
        @model = model
        @url = url
        @timeout = timeout
      end

      def analyze(metadata:, instructions:)
        uri = URI.join(@url.end_with?("/") ? @url : "#{@url}/", "api/chat")

        request = Net::HTTP::Post.new(uri)
        request["Content-Type"] = "application/json"

        request.body = JSON.generate(
          model: @model,
          stream: false,
          format: "json",
          options: { temperature: 0 },
          messages: [
            {
              role: "system",
              content: instructions
            },
            {
              role: "user",
              content: "Analyze this sanitized ActiveRecord metadata and return JSON findings:\n#{JSON.generate(metadata)}"
            }
          ]
        )

        response = Net::HTTP.start(
          uri.hostname,
          uri.port,
          use_ssl: uri.scheme == "https",
          open_timeout: 10,
          read_timeout: @timeout
        ) do |http|
          http.request(request)
        end

        unless response.is_a?(Net::HTTPSuccess)
          raise "Ollama request failed (HTTP #{response.code}): #{response.body}"
        end

        result = JSON.parse(response.body)
        result.dig("message", "content") ||
          raise("Ollama returned an empty response")
      rescue JSON::ParserError => e
        raise "Ollama returned invalid JSON: #{e.message}"
      rescue SocketError, Errno::ECONNREFUSED, Net::OpenTimeout, Net::ReadTimeout => e
        raise "Could not connect to Ollama at #{@url}: #{e.message}"
      end
    end
  end
end
