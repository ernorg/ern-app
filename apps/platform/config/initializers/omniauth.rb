# frozen_string_literal: true

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2,
    ENV.fetch("GOOGLE_CLIENT_ID", nil),
    ENV.fetch("GOOGLE_CLIENT_SECRET", nil),
    {
      scope: "email,profile",
      prompt: "select_account",
      callback_path: "/auth/google_oauth2/callback"
    }

  provider :github,
    ENV.fetch("GITHUB_CLIENT_ID", nil),
    ENV.fetch("GITHUB_CLIENT_SECRET", nil),
    {
      scope: "read:user,user:email",
      callback_path: "/auth/github/callback"
    }

  provider :linear,
    ENV.fetch("LINEAR_CLIENT_ID", nil),
    ENV.fetch("LINEAR_CLIENT_SECRET", nil),
    {
      scope: "read",
      callback_path: "/auth/linear/callback"
    }
end

OmniAuth.config.allowed_request_methods = [ :post ]
OmniAuth.config.logger = Logger.new(nil) if Rails.env.test?

OmniAuth.config.on_failure = proc do |env|
  error = env["omniauth.error"]
  strategy = env["omniauth.error.strategy"]&.name
  error_type = env["omniauth.error.type"]

  unless Rails.env.test?
    Rails.logger.warn(
      "[OmniAuth] Authentication failure strategy=#{strategy.inspect} " \
      "type=#{error_type.inspect} error=#{error&.class} message=#{error&.message}"
    )
  end

  [
    302,
    { "Location" => "/auth/failure", "Content-Type" => "text/html" },
    []
  ]
end
