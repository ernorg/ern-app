# frozen_string_literal: true

module Api
  module Public
    module V1
      class DocsController < ActionController::Base
        SPEC_PATH = File.expand_path("openapi.yaml", __dir__).freeze

        content_security_policy do |policy|
          policy.default_src :self
          policy.script_src  :self, :unsafe_inline, "https://cdn.jsdelivr.net"
          policy.style_src   :self, :unsafe_inline, "https://cdn.jsdelivr.net", "https://fonts.googleapis.com"
          policy.font_src    :self, :data, "https://fonts.gstatic.com", "https://cdn.jsdelivr.net", "https://fonts.scalar.com"
          policy.img_src     :self, :https, :data
          policy.connect_src :self, "https://cdn.jsdelivr.net", "https://proxy.scalar.com", "https://api.scalar.com"
          policy.worker_src  :self, :blob
          policy.object_src  :none
        end

        skip_forgery_protection

        before_action :disable_csp_nonces

        layout false

        # GET /api/public/v1/docs
        def show
          @mcp_server_url = "#{request.base_url}/mcp/sse"
        end

        # GET /api/public/v1/openapi
        def openapi
          spec = YAML.safe_load(File.read(SPEC_PATH), permitted_classes: [Date, Time])
          spec["servers"] = [{ "url" => "#{request.base_url}/api/public/v1" }]
          render json: spec
        end

        private

        def disable_csp_nonces
          request.content_security_policy_nonce_directives = []
        end
      end
    end
  end
end
