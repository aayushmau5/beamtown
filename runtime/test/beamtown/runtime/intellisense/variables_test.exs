defmodule Beamtown.Runtime.Intellisense.VariablesTest do
  use ExUnit.Case, async: true

  alias Beamtown.Runtime.Intellisense.Variables

  defp vars(text), do: Variables.scope(text).vars

  test "def parameters and the enclosing module" do
    scope = Variables.scope("defmodule G do\n  def greet(name, opts) do\n    ")
    assert scope.vars == ["name", "opts"]
    assert scope.module == "G"
  end

  test "guards do not hide parameters" do
    assert vars("defmodule G do\n  def b(y) when is_integer(y) do\n    ") == ["y"]
  end

  test "earlier matches in the script body" do
    assert vars("x = 1\ny = 2\n") == ["x", "y"]
  end

  test "fn parameters and case clause patterns" do
    assert vars("Enum.map(list, fn {k, v} ->\n  case k do\n    {:ok, inner} -> ") == [
             "inner",
             "k",
             "v"
           ]
  end

  test "fn clauses with guards" do
    assert vars("fn a, b when a > b -> ") == ["a", "b"]
  end

  test "with and for clauses" do
    assert vars("with {:ok, w} <- f(), n = w + 1 do\n  ") == ["n", "w"]
    assert vars("for item <- list, n = item * 2 do\n  ") == ["item", "n"]
  end

  test "another def's variables are not offered" do
    assert vars("defmodule G do\n  def a(zzz), do: zzz\n  def b(y) do\n    ") == ["y"]
  end

  test "script variables are not offered inside a module" do
    assert vars("x = 1\ndefmodule G do\n  def b do\n    ") == []
  end

  test "underscored and pinned names are skipped" do
    assert vars("case v do\n  {^p, _x, keep} -> ") == ["keep"]
  end

  test "nested modules" do
    assert Variables.scope("defmodule Outer do\n  defmodule Inner do\n    def f do\n      ").module ==
             "Outer.Inner"
  end

  test "text that cannot be read gives an empty scope" do
    assert Variables.scope("def (((").vars == []
  end

  test "with else clauses do not see the <- bindings" do
    assert vars("with {:ok, a} <- f(), {:ok, b} <- g(a) do\n  a\nelse\n  {:error, e} -> ") == [
             "e"
           ]
  end

  test "chained matches bind every variable" do
    assert vars("a = b = 1\n") == ["a", "b"]
  end

  test "binary pattern types are not variables" do
    assert vars("<<head::binary-size(2), rest::binary>> = bin\n") == ["head", "rest"]
  end
end
