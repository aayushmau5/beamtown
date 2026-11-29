defmodule Beamtown.Repo.Migrations.CreateHandlesValsVersions do
  use Ecto.Migration

  def change do
    create table(:handles) do
      add :name, :string, null: false
      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:handles, [:name])

    create table(:vals) do
      add :handle_id, references(:handles, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :current_version, :integer, null: false, default: 0
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:vals, [:handle_id, :name])
    create index(:vals, [:updated_at])

    create table(:val_versions) do
      add :val_id, references(:vals, on_delete: :delete_all), null: false
      add :version, :integer, null: false
      add :source, :text, null: false
      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:val_versions, [:val_id, :version])
  end
end
