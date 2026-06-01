# frozen_string_literal: true

if defined?(Aikido::Zen::AttackWave::Helpers)
  module Aikido
    module Zen
      module AttackWave
        module Helpers
          class << self
            def include_suspicious_payload?(context)
              context.payloads.each do |payload|
                next unless payload.source == :query

                value = payload.value.to_s.downcase
                length = value.length

                next if length < 5 || length > 1_000

                return true if SUSPICIOUS_SQL_KEYWORDS.any? { |keyword| value.include?(keyword) }
              end

              false
            end
          end
        end
      end
    end
  end
end

# Guard against NoMethodError when malformed HTTP headers produce empty parts
# after splitting on "_" (e.g. double underscores or trailing underscores).
# Local workaround for malformed header edge cases in aikido-zen.
if defined?(Aikido::Zen::Request)
  module Aikido
    module Zen
      class Request
        def normalized_headers
          @normalized_headers ||= env.slice(*BLESSED_CGI_HEADERS)
            .merge(env.select { |key, _| key.start_with?("HTTP_") })
            .transform_keys { |header|
              name = header.sub(/^HTTP_/, "").downcase
              name.split("_").filter_map { |part|
                next if part.empty?
                part[0].upcase + part[1..]
              }.join("-")
            }
        end
      end
    end
  end
end
