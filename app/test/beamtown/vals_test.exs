defmodule Beamtown.ValsTest do
  use Beamtown.DataCase, async: true

  alias Beamtown.{Accounts, Vals}

  setup do
    {:ok, handle} = Accounts.claim_handle("aayush")
    %{handle: handle}
  end

  test "create_val starts at version 1 with the default source", %{handle: handle} do
    assert {:ok, val} = Vals.create_val(handle, "hello")
    assert val.current_version == 1
    version = Vals.latest_version(val)
    assert version.version == 1
    assert version.source =~ "defmodule Hello"
  end

  test "val names are unique per handle", %{handle: handle} do
    {:ok, _} = Vals.create_val(handle, "hello")
    assert {:error, changeset} = Vals.create_val(handle, "hello")
    assert "is already taken" in errors_on(changeset).name
  end

  test "val names must be snake_case", %{handle: handle} do
    for bad <- ["Hello", "1st", "has-dash", "", "hello\n"] do
      assert {:error, _} = Vals.create_val(handle, bad)
    end
  end

  test "save_version appends and never rewrites", %{handle: handle} do
    {:ok, val} = Vals.create_val(handle, "hello")
    {:ok, v2} = Vals.save_version(val, "1 + 1")
    val = Vals.get_val("aayush", "hello")
    {:ok, v3} = Vals.save_version(val, "2 + 2")

    assert {v2.version, v3.version} == {2, 3}
    assert Vals.get_val("aayush", "hello").current_version == 3
    assert Vals.get_version(val, 2).source == "1 + 1"
    assert Vals.get_version(val, 1).source =~ "defmodule Hello"
  end

  test "an empty val can be saved", %{handle: handle} do
    {:ok, val} = Vals.create_val(handle, "hello")
    assert {:ok, %{source: ""}} = Vals.save_version(val, "")
  end

  test "get_val preloads the handle and key builds handle/val", %{handle: handle} do
    {:ok, _} = Vals.create_val(handle, "hello")
    val = Vals.get_val("aayush", "hello")
    assert val.handle.name == "aayush"
    assert Vals.key(val) == "aayush/hello"
    assert Vals.get_val("aayush", "nope") == nil
  end

  test "list_recent returns newest first", %{handle: handle} do
    {:ok, _} = Vals.create_val(handle, "first")
    {:ok, second} = Vals.create_val(handle, "second")
    {:ok, _} = Vals.save_version(second, "1")
    assert [%{name: "second"}, %{name: "first"}] = Vals.list_recent()
  end
end
