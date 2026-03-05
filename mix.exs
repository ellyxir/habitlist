defmodule Habitlist.MixProject do
  use Mix.Project

  def project do
    [
      app: :habitlist,
      version: "0.5.0",
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      listeners: [Phoenix.CodeReloader],
      dialyzer: [plt_add_apps: [:mix, :ex_unit]],
      test_coverage: [
        threshold: 90,
        ignore_modules: [
          # Release tasks - run in production only
          Habitlist.Release,
          # HTML template modules - just embed templates
          HabitlistWeb.PageHTML,
          HabitlistWeb.UserRegistrationHTML,
          HabitlistWeb.UserSettingsHTML,
          HabitlistWeb.UserSessionHTML,
          HabitlistWeb.ErrorHTML,
          # Infrastructure modules
          Habitlist.Repo,
          Habitlist.Application,
          Habitlist.Mailer,
          HabitlistWeb.Telemetry,
          HabitlistWeb.Endpoint,
          HabitlistWeb.Gettext,
          # UI component library - Phoenix generated
          HabitlistWeb.CoreComponents,
          # Test fixtures and support
          Habitlist.AccountsFixtures,
          Habitlist.ChecklistsFixtures,
          Habitlist.DataCase,
          HabitlistWeb.ConnCase
        ]
      ]
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {Habitlist.Application, []},
      extra_applications:
        [:logger, :runtime_tools, :crypto, :ssl] ++ extra_applications(Mix.target())
    ]
  end

  # wx/observer only in dev/prod, not test (CI doesn't have wxWidgets)
  defp extra_applications(:host) do
    if Mix.env() != :test, do: [:wx, :observer], else: []
  end

  defp extra_applications(_), do: []

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:bcrypt_elixir, "~> 3.0"},
      {:phoenix, "~> 1.8.1"},
      {:phoenix_ecto, "~> 4.5"},
      {:ecto_sql, "~> 3.13"},
      {:ecto_sqlite3, "~> 0.17"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.1.0"},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:phoenix_live_dashboard, "~> 0.8.3"},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.3", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.2.0",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1},
      {:swoosh, "~> 1.16"},
      {:gen_smtp, "~> 1.0"},
      {:castore, "~> 1.0"},
      {:req, "~> 0.5"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gettext, "~> 0.26"},
      {:jason, "~> 1.2"},
      {:dns_cluster, "~> 0.2.0"},
      {:bandit, "~> 1.5"},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      # Desktop application support (dev/prod only - requires wxWidgets)
      {:desktop, github: "elixir-desktop/desktop", only: [:dev, :prod]}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup", "assets.setup", "assets.build"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["compile", "tailwind habitlist", "esbuild habitlist"],
      "assets.deploy": [
        "tailwind habitlist --minify",
        "esbuild habitlist --minify",
        "phx.digest"
      ],
      precommit: ["compile --warning-as-errors", "deps.unlock --unused", "format", "test"]
    ]
  end
end
