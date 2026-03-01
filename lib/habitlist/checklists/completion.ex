defmodule Habitlist.Checklists.Completion do
  @moduledoc """
  Schema for daily task completions.

  Completions track whether a task was completed on a specific date.
  Uses CRDT-compatible LWW (Last-Writer-Wins) semantics:
  - UUID primary key for conflict-free ID generation
  - Client-generated `updated_at` timestamp for merge resolution
  - Unique constraint on [user_id, task_id, date] ensures one completion per task per day
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          user_id: integer() | nil,
          task_id: Ecto.UUID.t() | nil,
          date: Date.t() | nil,
          completed: boolean(),
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "completions" do
    belongs_to :user, Habitlist.Accounts.User
    belongs_to :task, Habitlist.Checklists.Task, type: :binary_id

    field :date, :date
    field :completed, :boolean, default: false
    field :updated_at, :utc_datetime_usec
  end

  @doc """
  Changeset for creating a new completion.
  """
  @spec create_changeset(t(), map()) :: Ecto.Changeset.t()
  def create_changeset(completion, attrs) do
    completion
    |> cast(attrs, [:date, :completed, :updated_at])
    |> validate_required([:date, :completed, :updated_at])
    |> unique_constraint([:user_id, :task_id, :date])
    |> foreign_key_constraint(:task_id, name: :completions_task_id_fkey)
  end

  @doc """
  Changeset for updating an existing completion.

  Validates that the new timestamp is not older than the existing one
  to enforce LWW (Last-Writer-Wins) semantics.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(completion, attrs) do
    completion
    |> cast(attrs, [:completed, :updated_at])
    |> validate_required([:completed, :updated_at])
    |> validate_lww_timestamp()
  end

  defp validate_lww_timestamp(changeset) do
    new_ts = get_change(changeset, :updated_at)
    old_ts = changeset.data.updated_at

    if new_ts && old_ts && DateTime.compare(new_ts, old_ts) == :lt do
      add_error(changeset, :updated_at, "must be newer than existing timestamp")
    else
      changeset
    end
  end
end
