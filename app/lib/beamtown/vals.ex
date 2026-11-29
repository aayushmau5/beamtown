defmodule Beamtown.Vals do
  import Ecto.Query

  alias Beamtown.Repo
  alias Beamtown.Accounts.Handle
  alias Beamtown.Vals.{Val, Version}

  @default_source """
  defmodule Hello do
    def greet(name), do: "hi \#{name}"
  end

  IO.puts(Hello.greet("world"))
  :ok
  """

  def key(%Val{handle: %Handle{name: handle}, name: name}), do: "#{handle}/#{name}"

  def change_val(attrs \\ %{}), do: Val.changeset(%Val{}, attrs)

  def create_val(%Handle{} = handle, name) do
    Repo.transaction(fn ->
      with {:ok, val} <-
             %Val{handle_id: handle.id} |> Val.changeset(%{name: name}) |> Repo.insert(),
           {:ok, _version} <- insert_version(val, 1, @default_source),
           {:ok, val} <- val |> Ecto.Changeset.change(current_version: 1) |> Repo.update() do
        %{val | handle: handle}
      else
        {:error, changeset} -> Repo.rollback(changeset)
      end
    end)
  end

  def save_version(%Val{id: id}, source) when is_binary(source) do
    Repo.transaction(fn ->
      val = Repo.one!(from v in Val, where: v.id == ^id, lock: "FOR UPDATE")
      next = val.current_version + 1

      with {:ok, version} <- insert_version(val, next, source),
           {:ok, _val} <- val |> Ecto.Changeset.change(current_version: next) |> Repo.update() do
        version
      else
        {:error, changeset} -> Repo.rollback(changeset)
      end
    end)
  end

  def get_val(handle_name, val_name) do
    Repo.one(
      from v in Val,
        join: h in assoc(v, :handle),
        where: h.name == ^handle_name and v.name == ^val_name,
        preload: [handle: h]
    )
  end

  def get_version(%Val{id: id}, n), do: Repo.get_by(Version, val_id: id, version: n)

  def latest_version(%Val{id: id, current_version: n}),
    do: Repo.get_by!(Version, val_id: id, version: n)

  def list_recent(limit \\ 50) do
    Repo.all(
      from v in Val,
        join: h in assoc(v, :handle),
        order_by: [desc: v.updated_at],
        limit: ^limit,
        preload: [handle: h]
    )
  end

  defp insert_version(val, n, source) do
    %Version{val_id: val.id}
    |> Version.changeset(%{version: n, source: source})
    |> Repo.insert()
  end
end
