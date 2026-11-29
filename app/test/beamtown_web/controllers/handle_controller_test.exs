defmodule BeamtownWeb.HandleControllerTest do
  use BeamtownWeb.ConnCase, async: true

  alias Beamtown.Accounts

  test "shows the form", %{conn: conn} do
    assert html_response(get(conn, ~p"/handle"), 200) =~ "Pick a handle"
  end

  test "claims a handle and stores it in the session", %{conn: conn} do
    conn = post(conn, ~p"/handle", %{"handle" => %{"name" => "aayush"}})
    assert redirected_to(conn) == ~p"/"
    assert get_session(conn, "handle_id") == Accounts.get_handle_by_name("aayush").id
  end

  test "returns to where you came from", %{conn: conn} do
    conn = post(conn, ~p"/handle", %{"handle" => %{"name" => "aayush"}, "return_to" => "/new"})
    assert redirected_to(conn) == "/new"
  end

  test "ignores off-site return paths", %{conn: conn} do
    conn =
      post(conn, ~p"/handle", %{"handle" => %{"name" => "aayush"}, "return_to" => "//evil.test"})

    assert redirected_to(conn) == ~p"/"
  end

  test "ignores unsafe return paths", %{conn: conn} do
    for path <- ["/\\evil.test", "/\t/evil.test"] do
      name = "user-#{System.unique_integer([:positive])}"
      conn = post(conn, ~p"/handle", %{"handle" => %{"name" => name}, "return_to" => path})
      assert redirected_to(conn) == ~p"/"
    end
  end

  test "shows the error for a taken handle", %{conn: conn} do
    {:ok, _} = Accounts.claim_handle("aayush")
    conn = post(conn, ~p"/handle", %{"handle" => %{"name" => "aayush"}})
    assert html_response(conn, 422) =~ "is already taken"
  end
end
