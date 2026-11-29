defmodule Beamtown.Vals.Val do
  use Ecto.Schema
  import Ecto.Changeset

  schema "vals" do
    field :name, :string
    field :current_version, :integer, default: 0
    belongs_to :handle, Beamtown.Accounts.Handle
    has_many :versions, Beamtown.Vals.Version
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(val, attrs) do
    val
    |> cast(attrs, [:name])
    |> validate_required([:name])
    |> validate_format(:name, ~r/^[a-z][a-z0-9_]{0,49}\z/,
      message: "Use snake_case: a lowercase letter, then letters, digits, or underscores"
    )
    |> unique_constraint(:name, name: :vals_handle_id_name_index, message: "is already taken")
  end
end
