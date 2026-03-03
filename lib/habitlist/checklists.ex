defmodule Habitlist.Checklists do
  @moduledoc """
  Context for managing daily checklists (tasks and completions).
  """
  import Ecto.Query

  alias Habitlist.Accounts.User
  alias Habitlist.Checklists.Completion
  alias Habitlist.Checklists.Task
  alias Habitlist.FractionalIndex
  alias Habitlist.Repo

  # --- Tasks ---

  @doc """
  Lists active (non-archived) tasks for a user, ordered by position.
  """
  @spec list_tasks(User.t()) :: [Task.t()]
  def list_tasks(%User{} = user) do
    Task
    |> where(user_id: ^user.id, archived: false)
    |> order_by([:position, :id])
    |> Repo.all()
  end

  @doc """
  Lists archived tasks for a user.
  """
  @spec list_archived_tasks(User.t()) :: [Task.t()]
  def list_archived_tasks(%User{} = user) do
    Task
    |> where(user_id: ^user.id, archived: true)
    |> order_by([:position, :id])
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
  Broadcasts `{:task_created, task}` to the user's tasks channel on success.
  """
  @spec create_task(User.t(), map()) :: {:ok, Task.t()} | {:error, Ecto.Changeset.t()}
  def create_task(%User{} = user, attrs) do
    # Handle both string and atom keys for position
    position = attrs[:position] || attrs["position"] || next_position(user)

    %Task{user_id: user.id}
    |> Task.create_changeset(Map.put(attrs, :position, position))
    |> Repo.insert()
    |> notify(user.id, :tasks, :task_created)
  end

  @doc """
  Updates a task's fields.

  Sets per-field LWW timestamps for changed fields.
  Broadcasts `{:task_updated, task}` to the user's tasks channel on success.
  """
  @spec update_task(Task.t(), map()) :: {:ok, Task.t()} | {:error, Ecto.Changeset.t()}
  def update_task(%Task{} = task, attrs) do
    task
    |> Task.update_changeset(attrs)
    |> Repo.update()
    |> notify(task.user_id, :tasks, :task_updated)
  end

  @doc """
  Archives or unarchives a task.

  Broadcasts `{:task_archived, task}` or `{:task_unarchived, task}` to the user's tasks channel on success.
  """
  @spec toggle_archived(Task.t(), boolean()) :: {:ok, Task.t()} | {:error, Ecto.Changeset.t()}
  def toggle_archived(%Task{} = task, archived) when is_boolean(archived) do
    event = if archived, do: :task_archived, else: :task_unarchived

    task
    |> Task.archive_changeset(archived)
    |> Repo.update()
    |> notify(task.user_id, :tasks, event)
  end

  @doc """
  Reorders a task by placing it between two other tasks.

  Calculates a new position using fractional indexing based on the positions
  of the neighboring tasks. Pass `nil` for `before_task` to move to the
  beginning, or `nil` for `after_task` to move to the end.

  Broadcasts `{:tasks_reordered, task}` to the user's tasks channel on success.
  This is a distinct event from `:task_updated` because reordering requires
  clients to re-sort their task lists, not just update a single item in place.
  """
  @spec reorder_task(Task.t(), Task.t() | nil, Task.t() | nil) ::
          {:ok, Task.t()} | {:error, Ecto.Changeset.t()}
  def reorder_task(%Task{} = task, before_task, after_task) do
    before_position = if before_task, do: before_task.position, else: nil
    after_position = if after_task, do: after_task.position, else: nil

    new_position = FractionalIndex.midpoint(before_position, after_position)

    task
    |> Task.update_changeset(%{position: new_position})
    |> Repo.update()
    |> notify(task.user_id, :tasks, :tasks_reordered)
  end

  # --- Completions ---

  @doc """
  Returns completions for a user on a specific date.

  Returns a map of task_id => completion for easy lookup.
  """
  @spec get_completions_for_date(User.t(), Date.t()) :: %{Ecto.UUID.t() => Completion.t()}
  def get_completions_for_date(%User{} = user, %Date{} = date) do
    Completion
    |> where(user_id: ^user.id, date: ^date)
    |> Repo.all()
    |> Map.new(&{&1.task_id, &1})
  end

  @doc """
  Toggles completion status for a task on a date.

  Uses upsert semantics: creates a new completion if none exists,
  or updates the existing one. The timestamp is used for LWW merge.

  The task must belong to the user (enforced via pattern matching).
  Returns `{:error, changeset}` if the timestamp is older than existing.
  Broadcasts `{:completion_toggled, task_id, date, completed}` to the user's completions channel on success.
  """
  @spec toggle_completion(User.t(), Task.t(), Date.t(), boolean(), DateTime.t() | nil) ::
          {:ok, Completion.t()} | {:error, Ecto.Changeset.t()}
  def toggle_completion(
        %User{id: user_id},
        %Task{id: task_id, user_id: user_id},
        %Date{} = date,
        completed,
        timestamp \\ nil
      ) do
    timestamp = timestamp || DateTime.utc_now(:microsecond)

    result =
      case Repo.get_by(Completion, user_id: user_id, task_id: task_id, date: date) do
        nil ->
          %Completion{user_id: user_id, task_id: task_id}
          |> Completion.create_changeset(%{
            date: date,
            completed: completed,
            updated_at: timestamp
          })
          |> Repo.insert()

        existing ->
          existing
          |> Completion.update_changeset(%{completed: completed, updated_at: timestamp})
          |> Repo.update()
      end

    notify_completion(result, user_id)
  end

  # --- PubSub notifications ---

  @spec notify({:ok, struct()} | {:error, term()}, integer(), :tasks | :completions, atom()) ::
          {:ok, struct()} | {:error, term()}
  defp notify({:ok, record} = result, user_id, channel, event) do
    Phoenix.PubSub.broadcast(Habitlist.PubSub, "user:#{user_id}:#{channel}", {event, record})
    result
  end

  defp notify(error, _user_id, _channel, _event), do: error

  @spec notify_completion({:ok, Completion.t()} | {:error, term()}, integer()) ::
          {:ok, Completion.t()} | {:error, term()}
  defp notify_completion({:ok, completion} = result, user_id) do
    Phoenix.PubSub.broadcast(
      Habitlist.PubSub,
      "user:#{user_id}:completions",
      {:completion_toggled, completion.task_id, completion.date, completion.completed}
    )

    result
  end

  defp notify_completion(error, _user_id), do: error

  # --- Position helpers ---

  @spec next_position(User.t()) :: String.t()
  defp next_position(%User{} = user) do
    last_task =
      Task
      |> where(user_id: ^user.id, archived: false)
      |> order_by(desc: :position)
      |> limit(1)
      |> Repo.one()

    case last_task do
      nil -> FractionalIndex.midpoint(nil, nil)
      task -> FractionalIndex.midpoint(task.position, nil)
    end
  end
end
