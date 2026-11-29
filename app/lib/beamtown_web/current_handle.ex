defmodule BeamtownWeb.CurrentHandle do
  import Plug.Conn

  alias Beamtown.Accounts

  def fetch_current_handle(conn, _opts) do
    handle = conn |> get_session("handle_id") |> load()
    assign(conn, :current_handle, handle)
  end

  def on_mount(:mount_current_handle, _params, session, socket) do
    {:cont, mount_handle(socket, session)}
  end

  def on_mount(:require_handle, _params, session, socket) do
    socket = mount_handle(socket, session)

    if socket.assigns.current_handle do
      {:cont, socket}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: "/handle?return_to=/new")}
    end
  end

  defp mount_handle(socket, session) do
    Phoenix.Component.assign_new(socket, :current_handle, fn -> load(session["handle_id"]) end)
  end

  defp load(nil), do: nil
  defp load(id), do: Accounts.get_handle(id)
end
