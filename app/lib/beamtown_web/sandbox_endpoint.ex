defmodule BeamtownWeb.SandboxEndpoint do
  use Phoenix.Endpoint, otp_app: :beamtown

  plug BeamtownWeb.Plugs.SandboxHeaders

  plug Plug.Static,
    at: "/",
    from: {:beamtown, "priv/sandbox"},
    gzip: true,
    brotli: true,
    headers: %{"cache-control" => "no-cache"}

  plug :not_found

  def not_found(conn, _opts) do
    conn |> Plug.Conn.send_resp(404, "not found") |> Plug.Conn.halt()
  end
end
