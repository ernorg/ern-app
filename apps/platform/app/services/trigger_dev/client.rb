# frozen_string_literal: true

module TriggerDev
  class Client
    BASE_URL = "https://api.trigger.dev"
    TIMEOUT = 10

    class Error < StandardError; end

    def trigger_task(task_id, payload, idempotency_key: nil)
      body = { payload: }
      body[:options] = { idempotencyKey: idempotency_key } if idempotency_key

      post("/api/v1/tasks/#{task_id}/trigger", body)
    end

    def retrieve_run(run_id)
      get("/api/v3/runs/#{run_id}")
    end

    private

    def secret_key
      @secret_key ||= ENV.fetch("TRIGGER_SECRET_KEY")
    end

    def get(path)
      uri = URI("#{BASE_URL}#{path}")
      request = Net::HTTP::Get.new(uri)
      request["Authorization"] = "Bearer #{secret_key}"
      request["Accept"] = "application/json"

      execute(uri, request)
    end

    def post(path, body)
      uri = URI("#{BASE_URL}#{path}")
      request = Net::HTTP::Post.new(uri)
      request["Authorization"] = "Bearer #{secret_key}"
      request["Content-Type"] = "application/json"
      request["Accept"] = "application/json"
      request.body = body.to_json

      execute(uri, request)
    end

    def execute(uri, request)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
        http.request(request)
      end

      parsed =
        begin
          JSON.parse(response.body)
        rescue JSON::ParserError
          { "error" => response.body }
        end

      unless response.is_a?(Net::HTTPSuccess)
        raise Error, "Trigger.dev API error (#{response.code}): #{parsed["error"] || response.body}"
      end

      parsed
    end
  end
end
