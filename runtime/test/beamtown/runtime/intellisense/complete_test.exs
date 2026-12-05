defmodule Beamtown.Runtime.Intellisense.CompleteTest do
  use ExUnit.Case, async: true

  alias Beamtown.Runtime.Intellisense.{Complete, Symbols}

  @val "defmodule Greeter do\n  def hello(name), do: name\n  defp secret, do: 1\nend\n"

  defp complete(source) do
    lines = String.split(source, "\n")

    symbols =
      case Symbols.from_source(source) do
        {:ok, symbols} -> symbols
        :error -> Symbols.empty()
      end

    Complete.complete(source, length(lines), String.length(List.last(lines)) + 1, symbols)
  end

  defp labels(items), do: Enum.map(items, & &1["label"])
  defp named(items, name), do: Enum.find(items, &(&1["name"] == name))

  test "aliases offer bundled modules" do
    assert "Enum" in labels(complete("En"))
  end

  test "dotted aliases offer the next segment" do
    assert "Fragment" in labels(complete("Code.Fr"))
  end

  test "dot calls offer functions with arities" do
    map = named(complete("Enum.ma"), "map")
    assert map["kind"] == "function"
    assert map["module"] == "Enum"
    assert map["arities"] == [2]
  end

  test "dot calls offer macros" do
    assert named(complete("Kernel.unl"), "unless")["kind"] == "macro"
  end

  test "the val's own modules complete before it runs" do
    assert "Greeter" in labels(complete(@val <> "Gre"))
    assert named(complete(@val <> "Greeter.he"), "hello")["arities"] == [1]
    assert complete(@val <> "Greeter.se") == []
  end

  test "the val's aliases resolve" do
    split = named(complete("alias String, as: S\nS.spl"), "split")
    assert split["module"] == "String"
  end

  test "erlang modules and their functions" do
    assert "lists" in labels(complete(":lis"))
    assert named(complete(":lists.reve"), "reverse")["arities"] == [1, 2]
  end

  test "bare names offer variables first, then Kernel" do
    assert [%{"kind" => "variable", "label" => "x_value"} | _] = complete("x_value = 1\nx_")
    assert named(complete("is_ato"), "is_atom")["module"] == "Kernel"
  end

  test "hidden modules are never offered" do
    refute Enum.any?(labels(complete("Bea")), &String.starts_with?(&1, "Beamtown"))
  end

  test "other contexts give nothing" do
    assert complete("%Str") == []
  end

  test "columns count UTF-16 code units, as the editor sends them" do
    source = "a = \"\u{1F600}\"; Enum.ma"
    column = String.length("a = \"") + 2 + String.length("\"; Enum.ma") + 1
    items = Complete.complete(source, 1, column, Symbols.empty())
    assert Enum.any?(items, &(&1["name"] == "map"))
  end
end
