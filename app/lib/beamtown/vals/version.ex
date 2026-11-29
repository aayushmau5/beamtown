defmodule Beamtown.Vals.Version do
  use Ecto.Schema
  import Ecto.Changeset

  schema "val_versions" do
    field :version, :integer
    field :source, :string
    belongs_to :val, Beamtown.Vals.Val
    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(version, attrs) do
    version
    |> cast(attrs, [:version, :source], empty_values: [])
    |> validate_required([:version])
    |> unique_constraint([:val_id, :version])
  end
end
