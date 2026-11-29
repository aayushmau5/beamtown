defmodule BeamtownWeb.NewValLiveTest do
  use BeamtownWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Beamtown.{Accounts, Vals}

  test "sends you to pick a handle first", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/handle?return_to=/new"}}} = live(conn, ~p"/new")
  end

  test "creates a val and opens its editor", %{conn: conn} do
    {:ok, handle} = Accounts.claim_handle("aayush")
    {:ok, view, _html} = conn |> put_handle(handle) |> live(~p"/new")

    view |> form("form", val: %{name: "hello"}) |> render_submit()

    assert_redirect(view, "/@aayush/hello")
    assert Vals.get_val("aayush", "hello")
  end

  test "shows name errors inline", %{conn: conn} do
    {:ok, handle} = Accounts.claim_handle("aayush")
    {:ok, view, _html} = conn |> put_handle(handle) |> live(~p"/new")

    html = view |> form("form", val: %{name: "Bad-Name"}) |> render_submit()
    assert html =~ "Use snake_case: a lowercase letter"
  end
end
