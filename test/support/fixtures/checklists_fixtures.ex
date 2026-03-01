defmodule Habitlist.ChecklistsFixtures do
  @moduledoc """
  Test fixtures for the Checklists context.
  """

  alias Habitlist.Checklists
  alias Habitlist.Checklists.Task
  alias Habitlist.Repo

  @doc """
  Creates a task for the given user.

  ## Options

    * `:id` - specific UUID (for testing deterministic ordering)
    * `:name` - task name (default: "Test task")
    * `:position` - position string (default: "n")
    * `:archived` - whether task is archived (default: false)
    * `:visibility` - :public or :private (default: :public)

  """
  @spec task_fixture(Habitlist.Accounts.User.t(), map()) :: Task.t()
  def task_fixture(user, attrs \\ %{}) do
    {archived, attrs} = Map.pop(attrs, :archived, false)
    {id, attrs} = Map.pop(attrs, :id)

    {:ok, task} =
      if id do
        # Insert directly with specific id for testing
        %Task{id: id, user_id: user.id}
        |> Task.create_changeset(Enum.into(attrs, %{name: "Test task", position: "n"}))
        |> Ecto.Changeset.put_change(:id, id)
        |> Repo.insert()
      else
        attrs
        |> Enum.into(%{name: "Test task", position: "n"})
        |> then(&Checklists.create_task(user, &1))
      end

    if archived do
      {:ok, task} = Checklists.toggle_archived(task, true)
      task
    else
      task
    end
  end
end
