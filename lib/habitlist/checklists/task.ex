defmodule Habitlist.Checklists.Task do
  @moduledoc """
  Schema for recurring daily tasks.

  Tasks use CRDT-compatible fields for local-first sync:
  - UUID primary key for conflict-free ID generation
  - Fractional indexing for position (string-based, lexicographic ordering)
  - Per-field LWW timestamps for field-level merge
  - Soft delete with LWW flag for archive/unarchive
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          user_id: integer() | nil,
          name: String.t() | nil,
          name_updated_at: DateTime.t() | nil,
          position: String.t() | nil,
          position_updated_at: DateTime.t() | nil,
          visibility: :public | :private | nil,
          visibility_updated_at: DateTime.t() | nil,
          archived: boolean(),
          archived_updated_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "tasks" do
    belongs_to :user, Habitlist.Accounts.User

    field :name, :string
    field :name_updated_at, :utc_datetime_usec

    field :position, :string
    field :position_updated_at, :utc_datetime_usec

    field :visibility, Ecto.Enum, values: [:public, :private], default: :public
    field :visibility_updated_at, :utc_datetime_usec

    field :archived, :boolean, default: false
    field :archived_updated_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating a new task.
  """
  @spec create_changeset(t(), map()) :: Ecto.Changeset.t()
  def create_changeset(task, attrs) do
    now = DateTime.utc_now(:microsecond)

    task
    |> cast(attrs, [:name, :position, :visibility])
    |> validate_required([:name, :position])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:position, min: 1, max: 1024)
    |> put_change(:name_updated_at, now)
    |> put_change(:position_updated_at, now)
    |> put_change(:visibility_updated_at, now)
    |> put_change(:archived_updated_at, now)
  end

  @doc """
  Changeset for updating task fields with per-field LWW timestamps.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(task, attrs) do
    now = DateTime.utc_now(:microsecond)

    task
    |> cast(attrs, [:name, :position, :visibility])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:position, min: 1, max: 1024)
    |> maybe_set_field_timestamp(:name, :name_updated_at, now)
    |> maybe_set_field_timestamp(:position, :position_updated_at, now)
    |> maybe_set_field_timestamp(:visibility, :visibility_updated_at, now)
  end

  @doc """
  Changeset for archiving/unarchiving a task.
  """
  @spec archive_changeset(t(), boolean()) :: Ecto.Changeset.t()
  def archive_changeset(task, archived) do
    now = DateTime.utc_now(:microsecond)

    task
    |> change(archived: archived, archived_updated_at: now)
  end

  defp maybe_set_field_timestamp(changeset, field, timestamp_field, now) do
    if get_change(changeset, field) do
      put_change(changeset, timestamp_field, now)
    else
      changeset
    end
  end
end
