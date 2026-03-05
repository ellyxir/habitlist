defmodule Habitlist.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    desktop_mode? = Application.get_env(:habitlist, :desktop_mode, false)

    # In desktop mode, set up directories and database before starting repo
    if desktop_mode?, do: setup_desktop()

    children = [
      HabitlistWeb.Telemetry,
      Habitlist.Repo,
      {DNSCluster, query: Application.get_env(:habitlist, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Habitlist.PubSub},
      # Start to serve requests, typically the last entry
      HabitlistWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Habitlist.Supervisor]
    {:ok, sup} = Supervisor.start_link(children, opts)

    # In desktop mode, run migrations and start window
    if desktop_mode?, do: start_desktop_window(sup)

    {:ok, sup}
  end

  defp setup_desktop do
    Habitlist.Desktop.ensure_directories!()
    create_session_table()
    Application.put_env(:habitlist, Habitlist.Repo, database: Habitlist.Desktop.database_path())
  end

  defp create_session_table do
    :ets.new(:habitlist_session, [:named_table, :public, read_concurrency: true])
  rescue
    ArgumentError -> :ok
  end

  if Code.ensure_loaded?(Desktop) do
    defp start_desktop_window(sup) do
      # Run migrations for fresh installs
      migrations_path = Ecto.Migrator.migrations_path(Habitlist.Repo)
      Ecto.Migrator.run(Habitlist.Repo, migrations_path, :up, all: true)

      # Start the desktop window
      window_module = Module.concat(Desktop, Window)

      Supervisor.start_child(sup, {
        window_module,
        [
          app: :habitlist,
          id: HabitlistWindow,
          title: "Habitlist",
          size: {1024, 768},
          url: &HabitlistWeb.Endpoint.url/0
        ]
      })
    end
  else
    defp start_desktop_window(_sup), do: :ok
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    HabitlistWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
