defmodule BeamtownWeb.Plugs.SandboxHeaders do
  @behaviour Plug

  import Plug.Conn

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    site = BeamtownWeb.Endpoint.url()

    conn
    # SharedArrayBuffer requires this
    # Windows from other origins can't hold a reference to this page through window.opener
    |> put_resp_header("cross-origin-opener-policy", "same-origin")
    # This page only loads cross-origin resources that explicitly allow it.
    |> put_resp_header("cross-origin-embedder-policy", "require-corp")
    |> put_resp_header("cross-origin-resource-policy", "cross-origin")
    |> put_resp_header("access-control-allow-origin", site)
    # Only the site origin may put this page in an iframe.
    |> put_resp_header("content-security-policy", "frame-ancestors #{site}")
  end
end
