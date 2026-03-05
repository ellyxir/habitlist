# Desktop-specific configuration
# Used when running as a native desktop application

import Config

config :habitlist, desktop_mode: true

# Desktop endpoint configuration
config :habitlist, HabitlistWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 0],
  server: true,
  secret_key_base: :crypto.strong_rand_bytes(64) |> Base.encode64(),
  code_reloader: false,
  debug_errors: false,
  check_origin: false

config :logger, level: :info
