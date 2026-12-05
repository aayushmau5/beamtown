defmodule Beamtown.Runtime.Intellisense.SymbolsTest do
  use ExUnit.Case, async: true

  alias Beamtown.Runtime.Intellisense.Symbols

  @source ~S'''
  defmodule Greeter do
    @moduledoc "Says hello."
    alias String, as: S

    @doc "Greets someone."
    @spec hello(String.t(), keyword()) :: String.t()
    def hello(name, opts \\ []), do: S.upcase(name)
    def hello(:x, _), do: "x"

    @doc false
    def hidden, do: 1

    defp secret(a), do: a

    defmacro shout(x), do: x

    defmodule Inner do
      def deep, do: :ok
    end
  end
  '''

  test "reads modules, functions, docs, specs, and aliases from source" do
    {:ok, %{modules: modules, aliases: aliases}} = Symbols.from_source(@source)

    greeter = Enum.find(modules, &(&1["name"] == "Greeter"))
    assert greeter["doc"] == "Says hello."

    assert [hello] = Enum.filter(greeter["functions"], &(&1["name"] == "hello"))
    assert hello["arity"] == 2
    assert hello["defaults"] == 1
    assert hello["kind"] == "function"
    assert hello["signature"] == "hello(name, opts \\\\ [])"
    assert hello["doc"] == "Greets someone."
    assert hello["specs"] == ["@spec hello(String.t(), keyword()) :: String.t()"]
    assert hello["private"] == false

    refute Enum.any?(greeter["functions"], &(&1["name"] == "hidden"))
    assert Enum.find(greeter["functions"], &(&1["name"] == "secret"))["private"] == true
    assert Enum.find(greeter["functions"], &(&1["name"] == "shout"))["kind"] == "macro"

    inner = Enum.find(modules, &(&1["name"] == "Greeter.Inner"))
    assert Enum.map(inner["functions"], & &1["name"]) == ["deep"]

    assert aliases == %{"S" => "String"}
  end

  test "public drops private functions" do
    {:ok, %{modules: modules}} = Symbols.from_source(@source)
    greeter = Enum.find(Symbols.public(modules), &(&1["name"] == "Greeter"))

    refute Enum.any?(greeter["functions"], &(&1["name"] == "secret"))
    refute Enum.any?(greeter["functions"], &Map.has_key?(&1, "private"))
  end

  test "resolves val modules and aliases" do
    {:ok, symbols} = Symbols.from_source(@source)

    assert Symbols.resolve(symbols, "Greeter") == "Greeter"
    assert Symbols.resolve(symbols, "S") == "String"
    assert Symbols.resolve(symbols, "Enum") == "Enum"
  end

  test "returns :error for source that does not parse" do
    assert Symbols.from_source("defmodule (") == :error
  end

  defp fns(source, module \\ "M") do
    {:ok, symbols} = Symbols.from_source(source)
    Symbols.find_module(symbols, module)["functions"]
  end

  test "specs attach by name and arity" do
    source = """
    defmodule M do
      @spec b(integer) :: integer
      @spec a(integer) :: integer
      def a(x), do: x
      def b(x), do: x
    end
    """

    functions = fns(source)
    assert Enum.find(functions, &(&1["name"] == "a"))["specs"] == ["@spec a(integer) :: integer"]
    assert Enum.find(functions, &(&1["name"] == "b"))["specs"] == ["@spec b(integer) :: integer"]
  end

  test "defdelegate is a public function" do
    functions = fns("defmodule M do\n  defdelegate d(x), to: Foo\nend")
    assert [%{"name" => "d", "arity" => 1, "kind" => "function", "private" => false}] = functions
  end

  test "reads multi, option, and as aliases" do
    source = """
    alias Foo.{Bar, Baz}
    alias Foo.Qux, warn: false
    alias Foo.Zed, as: Z, warn: false
    """

    {:ok, %{aliases: aliases}} = Symbols.from_source(source)

    assert aliases == %{
             "Bar" => "Foo.Bar",
             "Baz" => "Foo.Baz",
             "Qux" => "Foo.Qux",
             "Z" => "Foo.Zed"
           }
  end

  test "doc on a later clause is kept" do
    source = """
    defmodule M do
      def multi(1), do: 1
      @doc "later doc"
      def multi(2), do: 2
    end
    """

    assert [%{"doc" => "later doc"}] = fns(source)
  end

  test "pending doc does not leak past type attributes" do
    source = """
    defmodule M do
      @doc "pending"
      @type t :: integer
      def c, do: 1
    end
    """

    assert [%{"name" => "c", "doc" => ""}] = fns(source)
  end

  test "returns :error for invalid utf8" do
    assert Symbols.from_source(<<255, 254>>) == :error
  end
end
