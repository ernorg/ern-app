# frozen_string_literal: true

# Cursor (and other MCP clients) first try Streamable HTTP by POSTing to the configured URL.
# `fast-mcp` v1.6.0 only supports HTTP+SSE, so a POST to `/mcp/sse` hits `handle_sse_request`
# which returns a 405 with `id: null` — that error leaks onto the SSE stream and breaks the
# client's JSON-RPC validation. Intercept the POST before it reaches `fast-mcp` and return
# a clean 405 so the client falls back to SSE without side effects.
class McpStreamableHttpGuard
  BODY = '{"jsonrpc":"2.0","error":{"code":-32601,"message":"Streamable HTTP not supported. Use SSE transport."},"id":null}'

  def initialize(app)
    @app = app
  end

  def call(env)
    if env["PATH_INFO"] == "/mcp/sse" && env["REQUEST_METHOD"] == "POST"
      return [405, { "Content-Type" => "application/json" }, [BODY]]
    end

    @app.call(env)
  end
end

Rails.application.config.middleware.insert_before(FastMcp::Transports::RackTransport, McpStreamableHttpGuard)
