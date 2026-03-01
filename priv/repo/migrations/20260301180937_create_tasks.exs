defmodule Habitlist.Repo.Migrations.CreateTasks do
  use Ecto.Migration

  def change do
    create table(:tasks, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, on_delete: :delete_all), null: false

      add :name, :string, null: false
      add :name_updated_at, :utc_datetime_usec

      add :position, :string, null: false
      add :position_updated_at, :utc_datetime_usec

      add :visibility, :string, null: false, default: "public"
      add :visibility_updated_at, :utc_datetime_usec

      add :archived, :boolean, null: false, default: false
      add :archived_updated_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:tasks, [:user_id])
    create index(:tasks, [:user_id, :archived, :position])
  end
end
