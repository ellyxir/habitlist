defmodule Habitlist.Repo do
  use Ecto.Repo,
    otp_app: :habitlist,
    adapter: Ecto.Adapters.SQLite3
end
