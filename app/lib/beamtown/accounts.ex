defmodule Beamtown.Accounts do
  alias Beamtown.Repo
  alias Beamtown.Accounts.Handle

  def claim_handle(name) do
    %Handle{}
    |> Handle.changeset(%{name: name})
    |> Repo.insert()
  end

  def get_handle(id), do: Repo.get(Handle, id)

  def get_handle_by_name(name), do: Repo.get_by(Handle, name: name)

  def change_handle(attrs \\ %{}), do: Handle.changeset(%Handle{}, attrs)
end
