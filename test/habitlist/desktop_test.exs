defmodule Habitlist.DesktopTest do
  use ExUnit.Case, async: true

  alias Habitlist.Desktop

  describe "data_dir/0" do
    test "returns XDG_DATA_HOME based path when set" do
      System.put_env("XDG_DATA_HOME", "/tmp/test-xdg-data")

      try do
        assert Desktop.data_dir() == "/tmp/test-xdg-data/habitlist"
      after
        System.delete_env("XDG_DATA_HOME")
      end
    end

    test "falls back to ~/.local/share when XDG_DATA_HOME not set" do
      System.delete_env("XDG_DATA_HOME")
      home = Desktop.home()

      assert Desktop.data_dir() == Path.join([home, ".local", "share", "habitlist"])
    end
  end

  describe "config_dir/0" do
    test "returns XDG_CONFIG_HOME based path when set" do
      System.put_env("XDG_CONFIG_HOME", "/tmp/test-xdg-config")

      try do
        assert Desktop.config_dir() == "/tmp/test-xdg-config/habitlist"
      after
        System.delete_env("XDG_CONFIG_HOME")
      end
    end

    test "falls back to ~/.config when XDG_CONFIG_HOME not set" do
      System.delete_env("XDG_CONFIG_HOME")
      home = Desktop.home()

      assert Desktop.config_dir() == Path.join([home, ".config", "habitlist"])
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
