defmodule Beamtown.Runtime.IntellisenseTest do
  use ExUnit.Case, async: false

  defp call(request), do: GenServer.call(:intellisense, request, 5_000)

  test "completes, finds signatures, and checks through the registered server" do
    assert Enum.any?(call(["complete", "Enum.ma", 1, 8]), &(&1["name"] == "map"))

    assert %{"found" => true, "module" => "Enum", "name" => "map"} =
             call(["signature", "Enum.map(", 1, 10])

    assert %{"diagnostics" => [], "symbols" => []} = call(["check", "x = 1\n"])
  end

  test "keeps the last parsed symbols when the source does not parse" do
    call(["complete", "defmodule Greeter do\nend\nGre", 3, 4])

    labels =
      Enum.map(
        call(["complete", "defmodule Greeter do\nend\nGreeter.(\nGre", 4, 4]),
        & &1["label"]
      )

    assert "Greeter" in labels
  end

  test "answers malformed requests without crashing" do
    pid = Process.whereis(:intellisense)
    assert %{"error" => "bad request"} = call(["complete", 1, 2, 3])
    assert %{"error" => "bad request"} = call(["nope"])
    assert Process.whereis(:intellisense) == pid
  end

  test "a newer check replaces one that is waiting" do
    slow = "defmodule D do\n  Process.sleep(500)\nend\n"
    first = Task.async(fn -> call(["check", slow]) end)
    Process.sleep(50)
    second = Task.async(fn -> call(["check", "y = 1\n"]) end)
    Process.sleep(20)
    third = Task.async(fn -> call(["check", "z = 1\n"]) end)

    assert %{"diagnostics" => []} = Task.await(first, 5_000)
    assert %{"stale" => true} = Task.await(second, 5_000)
    assert %{"diagnostics" => []} = Task.await(third, 5_000)
  end

  test "a check process that dies answers its caller with an error" do
    slow = "defmodule E do\n  Process.sleep(500)\nend\n"
    task = Task.async(fn -> call(["check", slow]) end)
    Process.sleep(50)
    {pid, _ref, _from} = :sys.get_state(:intellisense).check
    Process.exit(pid, :kill)

    assert %{"error" => "check failed"} = Task.await(task, 5_000)
    assert %{"diagnostics" => []} = call(["check", "x = 1\n"])
  end

  test "symbols parses a val without compiling or running module bodies" do
    Process.register(self(), :symbols_probe)

    source =
      "defmodule Spy do\n  send(:symbols_probe, :ran)\n  @doc \"Hi.\"\n  def hi, do: :ok\nend\n"

    assert %{"diagnostics" => [], "symbols" => [spy]} = call(["symbols", source])
    assert spy["name"] == "Spy"
    assert [%{"name" => "hi", "doc" => "Hi."}] = spy["functions"]
    refute_receive :ran, 200
  end
end
