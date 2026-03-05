defmodule Habitlist.DesktopTest do
  use ExUnit.Case, async: true

  alias Habitlist.Desktop

  describe "os_type/0" do
    test "returns :windows or :unix" do
      assert Desktop.os_type() in [:windows, :unix]
    end
  end

  describe "data_dir/0 on unix" do
    test "returns XDG_DATA_HOME based path when set" do
      System.put_env("XDG_DATA_HOME", "/tmp/test-xdg-data")

      try do
        assert Desktop.unix_data_dir() == "/tmp/test-xdg-data/habitlist"
      after
        System.delete_env("XDG_DATA_HOME")
      end
    end

    test "falls back to ~/.local/share when XDG_DATA_HOME not set" do
      System.delete_env("XDG_DATA_HOME")
      home = Desktop.home()

      assert Desktop.unix_data_dir() == Path.join([home, ".local", "share", "habitlist"])
    end
  end

  describe "data_dir/0 on windows" do
    test "returns LOCALAPPDATA based path when set" do
      local_appdata = "C:\\Users\\Test\\AppData\\Local"
      System.put_env("LOCALAPPDATA", local_appdata)

      try do
        assert Desktop.windows_data_dir() == Path.join(local_appdata, "habitlist")
      after
        System.delete_env("LOCALAPPDATA")
      end
    end

    test "falls back to APPDATA when LOCALAPPDATA not set" do
      System.delete_env("LOCALAPPDATA")
      appdata = "C:\\Users\\Test\\AppData\\Roaming"
      System.put_env("APPDATA", appdata)

      try do
        assert Desktop.windows_data_dir() == Path.join(appdata, "habitlist")
      after
        System.delete_env("APPDATA")
      end
    end

    test "falls back to ~/AppData/Local when both env vars not set" do
      System.delete_env("LOCALAPPDATA")
      System.delete_env("APPDATA")
      home = Desktop.home()

      assert Desktop.windows_data_dir() == Path.join([home, "AppData/Local", "habitlist"])
    end
  end

  describe "config_dir/0 on unix" do
    test "returns XDG_CONFIG_HOME based path when set" do
      System.put_env("XDG_CONFIG_HOME", "/tmp/test-xdg-config")

      try do
        assert Desktop.unix_config_dir() == "/tmp/test-xdg-config/habitlist"
      after
        System.delete_env("XDG_CONFIG_HOME")
      end
    end

    test "falls back to ~/.config when XDG_CONFIG_HOME not set" do
      System.delete_env("XDG_CONFIG_HOME")
      home = Desktop.home()

      assert Desktop.unix_config_dir() == Path.join([home, ".config", "habitlist"])
    end
  end

  describe "config_dir/0 on windows" do
    test "returns APPDATA based path" do
      appdata = "C:\\Users\\Test\\AppData\\Roaming"
      System.put_env("APPDATA", appdata)

      try do
        assert Desktop.windows_config_dir() == Path.join(appdata, "habitlist")
      after
        System.delete_env("APPDATA")
      end
    end

    test "falls back to ~/AppData/Roaming when APPDATA not set" do
      System.delete_env("APPDATA")
      home = Desktop.home()

      assert Desktop.windows_config_dir() == Path.join([home, "AppData/Roaming", "habitlist"])
    end
  end

  describe "database_path/0" do
    test "returns path to database in data directory" do
      System.put_env("XDG_DATA_HOME", "/tmp/test-xdg-data")

      try do
        assert Desktop.database_path() == "/tmp/test-xdg-data/habitlist/habitlist.db"
      after
        System.delete_env("XDG_DATA_HOME")
      end
    end
  end

  describe "home/0" do
    test "returns user home directory" do
      home = Desktop.home()

      assert is_binary(home)
      assert String.length(home) > 0
    end
  end

  describe "ensure_directories!/0" do
    test "creates data and config directories" do
      test_base = "/tmp/habitlist-test-#{:rand.uniform(100_000)}"
      System.put_env("XDG_DATA_HOME", "#{test_base}/data")
      System.put_env("XDG_CONFIG_HOME", "#{test_base}/config")

      try do
        Desktop.ensure_directories!()

        assert File.dir?("#{test_base}/data/habitlist")
        assert File.dir?("#{test_base}/config/habitlist")
      after
        System.delete_env("XDG_DATA_HOME")
        System.delete_env("XDG_CONFIG_HOME")
        File.rm_rf!(test_base)
      end
    end
  end
end
