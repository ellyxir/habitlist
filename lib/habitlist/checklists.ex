defmodule Habitlist.Checklists do
  @moduledoc """
  Context for managing daily checklists (tasks and completions).
  """
  import Ecto.Query

  alias Habitlist.Accounts.User
  alias Habitlist.Checklists.Task
  alias Habitlist.Repo

  # --- Tasks ---

  @doc """
  Lists active (non-archived) tasks for a user, ordered by position.
  """
  @spec list_tasks(User.t()) :: [Task.t()]
  def list_tasks(%User{} = user) do
    Task
    |> where(user_id: ^user.id, archived: false)
    |> order_by(:position)
    |> Repo.all()
  end

  @doc """
  Lists archived tasks for a user.
  """
  @spec list_archived_tasks(User.t()) :: [Task.t()]
  def list_archived_tasks(%User{} = user) do
    Task
    |> where(user_id: ^user.id, archived: true)
    |> order_by(:position)
    |> Repo.all()
  end

  @doc """
  Gets a task by ID, scoped to a user.

  Raises `Ecto.NoResultsError` if not found or belongs to another user.
  """
  @spec get_task!(User.t(), Ecto.UUID.t()) :: Task.t()
  def get_task!(%User{} = user, id) do
    Task
    |> where(user_id: ^user.id, id: ^id)
    |> Repo.one!()
  end

  @doc """
  Creates a task for a user.

  Automatically assigns a position at the end of the list.
  """
  @spec create_task(User.t(), map()) :: {:ok, Task.t()} | {:error, Ecto.Changeset.t()}
  def create_task(%User{} = user, attrs) do
    position = attrs[:position] || next_position(user)

    %Task{user_id: user.id}
    |> Task.create_changeset(Map.put(attrs, :position, position))
    |> Repo.insert()
  end

  @doc """
  Updates a task's fields.

  Sets per-field LWW timestamps for changed fields.
  """
  @spec update_task(Task.t(), map()) :: {:ok, Task.t()} | {:error, Ecto.Changeset.t()}
  def update_task(%Task{} = task, attrs) do
    task
    |> Task.update_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Archives or unarchives a task.
  """
  @spec toggle_archived(Task.t(), boolean()) :: {:ok, Task.t()} | {:error, Ecto.Changeset.t()}
  def toggle_archived(%Task{} = task, archived) do
    task
    |> Task.archive_changeset(archived)
    |> Repo.update()
  end

  @doc """
  Permanently deletes a task.
  """
  @spec delete_task(Task.t()) :: {:ok, Task.t()} | {:error, Ecto.Changeset.t()}
  def delete_task(%Task{} = task) do
    Repo.delete(task)
  end

  # --- Position helpers ---

  @first_position "n"

  defp next_position(%User{} = user) do
    last_task =
      Task
      |> where(user_id: ^user.id, archived: false)
      |> order_by(desc: :position)
      |> limit(1)
      |> Repo.one()

    case last_task do
      nil -> @first_position
      task -> task.position <> "V"
    end
  end
end
