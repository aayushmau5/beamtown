defmodule Beamtown.Runtime.Intellisense.CheckTest do
  use ExUnit.Case, async: false

  alias Beamtown.Runtime.Intellisense.Check

  defp check_modules_loaded? do
    Enum.any?(:code.all_loaded(), fn {module, _} ->
      String.starts_with?(Atom.to_string(module), "Elixir.Beamtown.Check.")
    end)
  end

  defp probe do
    Process.register(self(), :check_probe)

    on_exit(fn ->
      if Process.whereis(:check_probe), do: Process.unregister(:check_probe)
    end)
  end

  test "top-level import, alias and require reach modules" do
    sources = [
      "import Enum, only: [map: 2]\ndefmodule M do\n  def f, do: map([1], & &1)\nend\nM.f()\n",
      "alias Enum, as: E\ndefmodule M2 do\n  def f, do: E.map([1], & &1)\nend\nM2.f()\n",
      "require Logger\ndefmodule M3 do\n  def f, do: Logger.info(\"x\")\nend\nM3.f()\n"
    ]

    for source <- sources do
      assert %{"diagnostics" => []} = Check.run(source)
    end
  end

  test "a user's own unused alias is reported" do
    assert %{"diagnostics" => diagnostics} =
             Check.run("defmodule U do\n  alias Enum, as: E\n  def f, do: 1\nend\n")

    assert Enum.any?(diagnostics, &(&1["message"] =~ "unused alias E"))
  end

  test "a clean val has no diagnostics and returns its public symbols" do
    source =
      "defmodule Hi do\n  @doc \"Says ok.\"\n  def go, do: hidden()\n  defp hidden, do: :ok\nend\nx = Hi.go()\n"

    assert %{"diagnostics" => [], "symbols" => [hi]} = Check.run(source)
    assert hi["name"] == "Hi"
    assert [%{"name" => "go", "doc" => "Says ok."}] = hi["functions"]
    refute check_modules_loaded?()
  end

  test "errors and warnings carry the user's lines and no hidden names" do
    source = "defmodule A do\n  def f(a) do\n    b = 1\n    a\n  end\nend\nnope(1)\n"
    %{"diagnostics" => diagnostics} = Check.run(source)

    assert Enum.any?(
             diagnostics,
             &(&1["severity"] == "warning" and &1["line"] == 3 and &1["message"] =~ "\"b\"")
           )

    error = Enum.find(diagnostics, &(&1["severity"] == "error"))
    assert error["line"] == 7
    assert error["message"] =~ "nope/1"
    refute error["message"] =~ "Script"
    refute Enum.any?(diagnostics, &(&1["message"] =~ "Beamtown"))
  end

  test "the script body never runs" do
    probe()
    assert %{"diagnostics" => []} = Check.run("send(:check_probe, :ran)\n:ok\n")
    refute_receive :ran, 100
  end

  test "module body side effects are discarded and cleaned up" do
    probe()

    source =
      "defmodule P do\n  send(:check_probe, :ran)\n  Process.register(spawn(fn -> Process.sleep(:infinity) end), :check_leak)\nend\n"

    Check.run(source)

    assert_receive :ran
    refute Process.whereis(:check_leak)
    refute check_modules_loaded?()
  end

  test "parse errors come back as diagnostics" do
    assert %{"diagnostics" => [%{"severity" => "error", "line" => 1}], "symbols" => []} =
             Check.run("x = (")
  end

  test "a module body that never finishes times out quietly" do
    source = "defmodule D do\n  Stream.repeatedly(fn -> 1 end) |> Enum.to_list()\nend\n"
    {micros, result} = :timer.tc(fn -> Check.run(source, 300) end)

    assert result["diagnostics"] == []
    assert micros < 1_500_000
    refute check_modules_loaded?()
  end
end
