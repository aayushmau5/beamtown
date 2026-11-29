defmodule BeamtownWeb.HomeLiveTest do
  use BeamtownWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Beamtown.{Accounts, Vals}

  test "lists recent vals with author and version", %{conn: conn} do
    {:ok, handle} = Accounts.claim_handle("aayush")
    {:ok, _} = Vals.create_val(handle, "hello")

    {:ok, _view, html} = live(conn, ~p"/")

    assert html =~ "hello"
    assert html =~ "@aayush"
    assert html =~ "v1"
    assert html =~ ~s(href="/@aayush/hello")
  end

  test "invites you to write the first val when empty", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/")
    assert html =~ "Write the first val"
  end
end
