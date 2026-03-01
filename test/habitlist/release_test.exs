defmodule Habitlist.ReleaseTest do
  @moduledoc """
  Tests for the release module.
  """
  use ExUnit.Case, async: true

  # Ensure module is loaded before checking exports
  Code.ensure_loaded(Habitlist.Release)

  describe "module definition" do
    test "migrate/0 is exported" do
      assert function_exported?(Habitlist.Release, :migrate, 0)
    end

    test "rollback/2 is exported" do
      assert function_exported?(Habitlist.Release, :rollback, 2)
    end
  end
end
