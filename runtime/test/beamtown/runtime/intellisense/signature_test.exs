defmodule Beamtown.Runtime.Intellisense.SignatureTest do
  use ExUnit.Case, async: true

  alias Beamtown.Runtime.Intellisense.{Signature, Symbols}

  defp at_end(source, symbols \\ Symbols.empty()) do
    lines = String.split(source, "\n")
    Signature.signature(source, length(lines), String.length(List.last(lines)) + 1, symbols)
  end

  test "remote calls report the active argument" do
    assert at_end("Enum.reduce(list, 0, ") ==
             %{
               "found" => true,
               "module" => "Enum",
               "name" => "reduce",
               "arity" => 3,
               "active_arg" => 2
             }
  end

  test "the innermost call wins" do
    assert %{"module" => "String", "name" => "split", "arity" => 1, "active_arg" => 0} =
             at_end("Enum.map(list, String.split(")
  end

  test "a pipe counts as the first argument" do
    assert %{"module" => "Enum", "name" => "map", "arity" => 2, "active_arg" => 1} =
             at_end("list |> Enum.map(")
  end

  test "aliases resolve" do
    assert %{"module" => "String", "name" => "split"} = at_end("alias String, as: S\nS.split(")
  end

  test "local calls to the val's own functions" do
    {:ok, symbols} = Symbols.from_source("defmodule G do\n  def hello(a, b), do: a\nend")

    assert %{"module" => "G", "name" => "hello", "arity" => 2, "active_arg" => 1} =
             at_end(
               "defmodule G do\n  def hello(a, b), do: a\n  def run do\n    hello(1, ",
               symbols
             )
  end

  test "other local calls go to Kernel" do
    assert %{"module" => "Kernel", "name" => "is_atom", "active_arg" => 0} = at_end("is_atom(")
  end

  test "outside a call" do
    assert at_end("x = 1") == %{"found" => false}
  end
end
