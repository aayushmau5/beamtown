defmodule BeamtownWeb.EditorLiveTest do
  use BeamtownWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Beamtown.{Accounts, Vals}

  setup do
    {:ok, owner} = Accounts.claim_handle("aayush")
    {:ok, val} = Vals.create_val(owner, "hello")
    %{owner: owner, val: val}
  end

  test "renders the header and workbench", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/@aayush/hello")

    assert html =~ "hello"
    assert html =~ "by @aayush"
    assert html =~ "version 1"
    assert html =~ ~s(phx-hook="ValEditor")
    assert html =~ ~s(data-key="aayush/hello")
    assert html =~ ~s(data-docs-url="/docs/elixir-#{System.version()}.json")
    assert html =~ "defmodule Hello"
  end

  test "owner saves a new version", %{conn: conn, owner: owner} do
    {:ok, view, _html} = conn |> put_handle(owner) |> live("/@aayush/hello")

    assert render_hook(view, "save", %{"source" => "1 + 1"}) =~ "version 2"
    assert Vals.get_val("aayush", "hello").current_version == 2
  end

  test "others get a read-only workbench and cannot save", %{conn: conn} do
    {:ok, other} = Accounts.claim_handle("grace")
    {:ok, view, html} = conn |> put_handle(other) |> live("/@aayush/hello")

    assert html =~ ~s(data-read-only="true")
    render_hook(view, "save", %{"source" => "evil"})
    assert Vals.get_val("aayush", "hello").current_version == 1
  end

  test "an old version is read-only for the owner", %{conn: conn, owner: owner, val: val} do
    {:ok, _} = Vals.save_version(val, "2 + 2")
    {:ok, _view, html} = conn |> put_handle(owner) |> live("/@aayush/hello/v/1")

    assert html =~ ~s(data-read-only="true")
    assert html =~ "defmodule Hello"
  end

  test "404s for a missing val or a path without @", %{conn: conn} do
    assert_error_sent 404, fn -> get(conn, "/@aayush/nope") end
    assert_error_sent 404, fn -> get(conn, "/aayush/hello") end
    assert_error_sent 404, fn -> get(conn, "/@aayush/hello/v/99999999999") end
  end
end
