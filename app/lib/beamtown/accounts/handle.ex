defmodule Beamtown.Accounts.Handle do
  use Ecto.Schema
  import Ecto.Changeset

  schema "handles" do
    field :name, :string
    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(handle, attrs) do
    handle
    |> cast(attrs, [:name])
    |> validate_required([:name])
    |> validate_format(:name, ~r/^[a-z0-9-]{2,30}\z/,
      message: "Use 2 to 30 lowercase letters, digits, or dashes"
    )
    |> unique_constraint(:name, message: "is already taken")
  end
end
