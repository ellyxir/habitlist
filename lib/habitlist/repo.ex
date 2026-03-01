defmodule Habitlist.Repo do
  use Ecto.Repo,
    otp_app: :habitlist,
    adapter: Ecto.Adapters.Postgres
end
