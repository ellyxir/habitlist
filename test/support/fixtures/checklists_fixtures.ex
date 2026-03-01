defmodule Habitlist.ChecklistsFixtures do
  @moduledoc """
  Test fixtures for the Checklists context.
  """

  alias Habitlist.Checklists

  @doc """
  Creates a task for the given user.

  ## Options

    * `:name` - task name (default: "Test task")
    * `:position` - position string (default: "n")
    * `:archived` - whether task is archived (default: false)
    * `:visibility` - :public or :private (default: :public)

  """
  @spec task_fixture(Habitlist.Accounts.User.t(), map()) :: Habitlist.Checklists.Task.t()
  def task_fixture(user, attrs \\ %{}) do
    {archived, attrs} = Map.pop(attrs, :archived, false)

    {:ok, task} =
      attrs
      |> Enum.into(%{name: "Test task", position: "n"})
      |> then(&Checklists.create_task(user, &1))

    if archived do
      {:ok, task} = Checklists.toggle_archived(task, true)
      task
    else
      task
    end
  end
end
