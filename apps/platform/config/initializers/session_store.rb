# frozen_string_literal: true

# Configure the session store
# Sessions expire after 1 week of inactivity

Rails.application.config.session_store :cookie_store,
  key: "_ern_session",
  expire_after: 7.days,
  secure: Rails.env.production?,
  httponly: true,
  same_site: :lax
