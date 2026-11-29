defmodule BeamtownWeb.PageControllerTest do
  use BeamtownWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "beamtown"
  end
end
