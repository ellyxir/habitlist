defmodule Habitlist.Repo.Migrations.NormalizeTaskPositions do
  @moduledoc """
  Migrates old V-style positions (e.g., "nV", "nVV") to new fractional index
  positions using lowercase a-z alphabet.

  The old naive algorithm appended "V" to create new positions, but "V" (ASCII 86)
  sorts before lowercase letters (ASCII 97+), causing ordering bugs when mixing
  old and new position formats.
  """
  use Ecto.Migration

  import Ecto.Query

  alias Habitlist.FractionalIndex

  def up do
    # Get all distinct user_ids that have tasks
    user_ids =
      from(t in "tasks", select: t.user_id, distinct: true)
      |> repo().all()

    # For each user, reassign positions in order
    for user_id <- user_ids do
      tasks =
        from(t in "tasks",
          where: t.user_id == ^user_id,
          order_by: [asc: t.position, asc: t.id],
          select: %{id: t.id}
        )
        |> repo().all()

      # Reassign positions using fractional indexing
      {_last_position, updates} =
        Enum.reduce(tasks, {nil, []}, fn task, {prev_position, acc} ->
          new_position = FractionalIndex.midpoint(prev_position, nil)
          {new_position, [{task.id, new_position} | acc]}
        end)

      # Apply updates
      for {task_id, new_position} <- updates do
        from(t in "tasks", where: t.id == ^task_id)
        |> repo().update_all(set: [position: new_position])
      end
    end
  end

  def down do
    # No rollback - positions are just reordered, not lost
    :ok
  end
end
