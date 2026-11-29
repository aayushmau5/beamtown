defmodule BeamtownWeb.Plugs.CrossOriginIsolationTest do
  use BeamtownWeb.ConnCase, async: true

  test "site pages are cross-origin isolated", %{conn: conn} do
    conn = get(conn, "/")

    assert get_resp_header(conn, "cross-origin-opener-policy") == ["same-origin"]
    assert get_resp_header(conn, "cross-origin-embedder-policy") == ["require-corp"]
  end
end
