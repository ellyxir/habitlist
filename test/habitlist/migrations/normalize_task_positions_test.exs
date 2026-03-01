defmodule Habitlist.Repo.Migrations.NormalizeTaskPositionsTest do
  @moduledoc """
  Tests for the position normalization logic used by the migration.

  Note: The actual migration module cannot be easily unit-tested because
  it depends on Ecto.Migration's runner process. Instead, we test that:
  1. The FractionalIndex module correctly generates sequential positions
  2. Sequential positions sort correctly
  """
  use ExUnit.Case, async: true

  alias Habitlist.FractionalIndex

  describe "position generation for migration" do
    test "generates strictly increasing positions for sequential tasks" do
      # Simulate what the migration does: generate positions sequentially
      positions =
        Enum.reduce(1..10, {nil, []}, fn _i, {prev, acc} ->
          new_pos = FractionalIndex.midpoint(prev, nil)
          {new_pos, [new_pos | acc]}
        end)
        |> elem(1)
        |> Enum.reverse()

      # Verify positions are strictly increasing lexicographically
      assert positions == Enum.sort(positions)
      assert positions == Enum.uniq(positions)
    end

    test "generated positions use only lowercase a-z" do
      positions =
        Enum.reduce(1..20, {nil, []}, fn _i, {prev, acc} ->
          new_pos = FractionalIndex.midpoint(prev, nil)
          {new_pos, [new_pos | acc]}
        end)
        |> elem(1)

      assert Enum.all?(positions, &String.match?(&1, ~r/^[a-z]+$/))
    end

    test "old V-style positions sort incorrectly with new a-z positions" do
      # This documents why the migration was needed
      old_positions = ["nV", "nVV", "nVVV"]
      new_position = FractionalIndex.midpoint("nV", "nVV")

      # The new position should be between nV and nVV, but due to ASCII ordering...
      sorted = Enum.sort(old_positions ++ [new_position])

      # This demonstrates the bug: 'a' > 'V' in ASCII, so the midpoint
      # ends up AFTER nVVV instead of between nV and nVV
      refute sorted == ["nV", new_position, "nVV", "nVVV"]
    end
  end
end
