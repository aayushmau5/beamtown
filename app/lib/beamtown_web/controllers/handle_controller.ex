defmodule BeamtownWeb.HandleController do
  use BeamtownWeb, :controller

  alias Beamtown.Accounts

  def new(conn, params) do
    render(conn, :new,
      form: Phoenix.Component.to_form(Accounts.change_handle(), as: "handle"),
      return_to: params["return_to"]
    )
  end

  def create(conn, %{"handle" => %{"name" => name}} = params) do
    case Accounts.claim_handle(name) do
      {:ok, handle} ->
        conn
        |> put_session("handle_id", handle.id)
        |> configure_session(renew: true)
        |> redirect(to: safe_return(params["return_to"]))

      {:error, changeset} ->
        conn
        |> put_status(422)
        |> render(:new,
          form: Phoenix.Component.to_form(changeset, as: "handle"),
          return_to: params["return_to"]
        )
    end
  end

  defp safe_return(path) when is_binary(path) do
    if Phoenix.URL.classify_local_path(path) == :ok, do: path, else: ~p"/"
  end

  defp safe_return(_), do: ~p"/"
end
