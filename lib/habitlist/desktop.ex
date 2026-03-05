defmodule Habitlist.Desktop do
  @moduledoc """
  Desktop application utilities for XDG-compliant directory management.

  Provides functions to determine appropriate paths for data and configuration
  storage following the XDG Base Directory Specification on Linux.
  """

  @app_name "habitlist"

  @doc """
  Returns the user's home directory.
  """
  @spec home() :: String.t()
  def home do
    {:ok, [[home]]} = :init.get_argument(:home)
    List.to_string(home)
  end

  @doc """
  Returns the XDG data directory for habitlist.

  Uses `$XDG_DATA_HOME/habitlist` if set, otherwise `~/.local/share/habitlist`.
  """
  @spec data_dir() :: String.t()
  def data_dir do
    base =
      case System.get_env("XDG_DATA_HOME") do
        nil -> Path.join([home(), ".local", "share"])
        dir -> dir
      end

    Path.join(base, @app_name)
  end

  @doc """
  Returns the XDG config directory for habitlist.

  Uses `$XDG_CONFIG_HOME/habitlist` if set, otherwise `~/.config/habitlist`.
  """
  @spec config_dir() :: String.t()
  def config_dir do
    base =
      case System.get_env("XDG_CONFIG_HOME") do
        nil -> Path.join(home(), ".config")
        dir -> dir
      end

    Path.join(base, @app_name)
  end

  @doc """
  Returns the path to the SQLite database file.
  """
  @spec database_path() :: String.t()
  def database_path do
    Path.join(data_dir(), "habitlist.db")
  end

  @doc """
  Ensures data and config directories exist.

  Creates them with appropriate permissions if they don't exist.
  """
  @spec ensure_directories!() :: :ok
  def ensure_directories! do
    File.mkdir_p!(data_dir())
    File.mkdir_p!(config_dir())
    :ok
  end
end
