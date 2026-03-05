defmodule Habitlist.Desktop do
  @moduledoc """
  Desktop application utilities for platform-specific directory management.

  Provides functions to determine appropriate paths for data and configuration
  storage following platform conventions:
  - Linux/macOS: XDG Base Directory Specification
  - Windows: %LOCALAPPDATA% and %APPDATA%
  """

  @app_name "habitlist"

  @doc """
  Returns the detected operating system type.
  """
  @spec os_type() :: :windows | :unix
  def os_type do
    case :os.type() do
      {:win32, _} -> :windows
      _ -> :unix
    end
  end

  @doc """
  Returns the user's home directory.
  """
  @spec home() :: String.t()
  def home do
    {:ok, [[home]]} = :init.get_argument(:home)
    List.to_string(home)
  end

  @doc """
  Returns the data directory for habitlist.

  Platform-specific:
  - Unix: Uses `$XDG_DATA_HOME/habitlist` if set, otherwise `~/.local/share/habitlist`
  - Windows: Uses `%LOCALAPPDATA%\\habitlist` if set, otherwise `%APPDATA%\\habitlist`
  """
  @spec data_dir() :: String.t()
  def data_dir do
    case os_type() do
      :windows -> windows_data_dir()
      :unix -> unix_data_dir()
    end
  end

  @doc """
  Returns the Unix/XDG data directory for habitlist.

  Uses `$XDG_DATA_HOME/habitlist` if set, otherwise `~/.local/share/habitlist`.
  """
  @spec unix_data_dir() :: String.t()
  def unix_data_dir do
    base =
      case System.get_env("XDG_DATA_HOME") do
        nil -> Path.join([home(), ".local", "share"])
        dir -> dir
      end

    Path.join(base, @app_name)
  end

  @doc """
  Returns the Windows data directory for habitlist.

  Uses `%LOCALAPPDATA%` if available, falling back to `%APPDATA%`,
  then to `~/AppData/Local` if neither is set.
  """
  @spec windows_data_dir() :: String.t()
  def windows_data_dir do
    base =
      System.get_env("LOCALAPPDATA") ||
        System.get_env("APPDATA") ||
        Path.join(home(), "AppData/Local")

    Path.join(base, @app_name)
  end

  @doc """
  Returns the config directory for habitlist.

  Platform-specific:
  - Unix: Uses `$XDG_CONFIG_HOME/habitlist` if set, otherwise `~/.config/habitlist`
  - Windows: Uses `%APPDATA%\\habitlist`
  """
  @spec config_dir() :: String.t()
  def config_dir do
    case os_type() do
      :windows -> windows_config_dir()
      :unix -> unix_config_dir()
    end
  end

  @doc """
  Returns the Unix/XDG config directory for habitlist.

  Uses `$XDG_CONFIG_HOME/habitlist` if set, otherwise `~/.config/habitlist`.
  """
  @spec unix_config_dir() :: String.t()
  def unix_config_dir do
    base =
      case System.get_env("XDG_CONFIG_HOME") do
        nil -> Path.join(home(), ".config")
        dir -> dir
      end

    Path.join(base, @app_name)
  end

  @doc """
  Returns the Windows config directory for habitlist.

  Uses `%APPDATA%` if available, falling back to `~/AppData/Roaming`.
  """
  @spec windows_config_dir() :: String.t()
  def windows_config_dir do
    base = System.get_env("APPDATA") || Path.join(home(), "AppData/Roaming")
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
