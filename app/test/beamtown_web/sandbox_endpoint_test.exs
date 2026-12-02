defmodule BeamtownWeb.SandboxEndpointTest do
  use ExUnit.Case, async: true

  import Plug.Test
  import Plug.Conn

  test "every response carries isolation, CORP, CORS, and frame-ancestors headers" do
    conn = conn(:get, "/missing.txt") |> BeamtownWeb.SandboxEndpoint.call([])

    assert conn.status == 404
    assert get_resp_header(conn, "cross-origin-opener-policy") == ["same-origin"]
    assert get_resp_header(conn, "cross-origin-embedder-policy") == ["require-corp"]
    assert get_resp_header(conn, "cross-origin-resource-policy") == ["cross-origin"]
    assert get_resp_header(conn, "access-control-allow-origin") == [BeamtownWeb.Endpoint.url()]

    assert get_resp_header(conn, "content-security-policy") == [
             "frame-ancestors #{BeamtownWeb.Endpoint.url()}"
           ]
  end
end
