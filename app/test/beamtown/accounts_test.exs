defmodule Beamtown.AccountsTest do
  use Beamtown.DataCase, async: true

  alias Beamtown.Accounts

  test "claims a free handle" do
    assert {:ok, handle} = Accounts.claim_handle("aayush")
    assert handle.name == "aayush"
    assert Accounts.get_handle_by_name("aayush").id == handle.id
  end

  test "rejects a taken handle" do
    {:ok, _} = Accounts.claim_handle("aayush")
    assert {:error, changeset} = Accounts.claim_handle("aayush")
    assert "is already taken" in errors_on(changeset).name
  end

  test "rejects handles that break the rules" do
    for bad <- ["a", "Has-Caps", "under_score", String.duplicate("a", 31), "sp ace", "ab\n"] do
      assert {:error, changeset} = Accounts.claim_handle(bad)
      assert errors_on(changeset).name != []
    end
  end

  test "accepts dashes and digits" do
    assert {:ok, _} = Accounts.claim_handle("my-handle-2")
  end
end
