defmodule Habitlist.Repo.Migrations.CreateCompletions do
  use Ecto.Migration

  def change do
    create table(:completions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :task_id, references(:tasks, type: :binary_id, on_delete: :delete_all), null: false
      add :date, :date, null: false
      add :completed, :boolean, null: false, default: false
      add :updated_at, :utc_datetime_usec, null: false
    end

    create unique_index(:completions, [:user_id, :task_id, :date])
    create index(:completions, [:user_id, :date])
  end
end
