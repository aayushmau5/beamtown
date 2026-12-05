defmodule Beamtown.Runtime.ValCompilerTest do
  use ExUnit.Case, async: true

  alias Beamtown.Runtime.ValCompiler

  defp run(key, source) do
    {:ok, quoted} = ValCompiler.prepare(key, source)
    ValCompiler.eval(quoted, ValCompiler.prefix(key))
  end

  test "prefix camelizes handle and val, dashes become underscores" do
    assert ValCompiler.prefix("aayush/hello") == Beamtown.Vals.Aayush.Hello
    assert ValCompiler.prefix("my-handle/my_val") == Beamtown.Vals.MyHandle.MyVal
  end

  test "defines modules under the prefix and runs the script body" do
    source = """
    defmodule Greeter do
      def hello(name), do: "hi " <> Helper.up(name)
      defmodule Inner do
        def x, do: Greeter.hello("in")
      end
    end

    defmodule Helper do
      def up(s), do: String.upcase(s)
    end

    Greeter.hello("ada") <> " / " <> Greeter.Inner.x()
    """

    assert {:ok, "hi ADA / hi IN"} = run("compiler-a/names", source)
    assert Code.ensure_loaded?(Beamtown.Vals.CompilerA.Names.Greeter.Inner)
    refute Code.ensure_loaded?(Greeter)
  end

  test "two vals can define the same module name" do
    assert {:ok, 1} = run("compiler-b/one", "defmodule Same do\n def v, do: 1\nend\nSame.v()")
    assert {:ok, 2} = run("compiler-b/two", "defmodule Same do\n def v, do: 2\nend\nSame.v()")
    assert apply(Beamtown.Vals.CompilerB.One.Same, :v, []) == 1
  end

  test "rejects module names that are not plain aliases" do
    for name <- [":lists", "Elixir.Enum", "__MODULE__"] do
      assert {:error, [diag]} = ValCompiler.prepare("compiler-c/bad", "defmodule #{name} do\nend")
      assert diag.line == 1
      assert diag.message =~ "plain alias"
    end
  end

  test "reports syntax errors with a position" do
    assert {:error, [diag]} = ValCompiler.prepare("compiler-d/syntax", "x = 1\ny = (\n")
    assert diag.severity == "error"
    assert diag.line >= 2
  end

  test "reports compile errors with the line in the user's file" do
    source = "defmodule Broken do\n  def a, do: nope()\nend\n"
    assert {:compile_error, diags} = run("compiler-e/broken", source)
    assert Enum.any?(diags, &(&1.line == 2 and &1.message =~ "nope"))
  end

  test "reports exceptions with a stacktrace trimmed to the val" do
    source = "defmodule Boom do\n  def go, do: raise \"boom\"\nend\nBoom.go()\n"
    assert {:exception, message, stacktrace} = run("compiler-f/boom", source)
    assert message =~ "boom"
    assert stacktrace =~ "val.ex:2"
    refute stacktrace =~ "elixir_eval"
  end

  test "hides the module prefix in compile errors and stacktraces" do
    broken = "defmodule Broken do\n  def a, do: nope()\nend\n"
    assert {:compile_error, diags} = run("compiler-h/broken", broken)
    assert Enum.all?(diags, &(not (&1.message =~ "Beamtown.Vals")))
    assert Enum.any?(diags, &(&1.message =~ "Broken"))

    boom = "defmodule Boom do\n  def go, do: raise \"boom\"\nend\nBoom.go()\n"
    assert {:exception, message, stacktrace} = run("compiler-h/boom", boom)
    refute message =~ "Beamtown.Vals"
    refute stacktrace =~ "Beamtown.Vals"
    assert stacktrace =~ "Boom.go/0"
  end

  test "reports throws and exits as exceptions" do
    assert {:exception, message, _} = run("compiler-g/throw", "throw(:nope)")
    assert message =~ "throw"
  end

  test "rejects nested modules that escape the namespace" do
    for name <- [":escaped_mod", "Elixir.Escaped"] do
      source = "defmodule A do\n  defmodule #{name} do\n  end\nend"
      assert {:error, [diag]} = ValCompiler.prepare("compiler-i/nested", source)
      assert diag.line == 2
      assert diag.message =~ "plain alias"
    end
  end

  test "rejects defmodule outside the top level and module bodies" do
    source = "if true do\n  defmodule Hidden do\n  end\nend"
    assert {:error, [diag]} = ValCompiler.prepare("compiler-j/hidden", source)
    assert diag.line == 2
    assert diag.message =~ "top level"
    refute Code.ensure_loaded?(Hidden)
  end

  test "a user alias cannot redirect a top-level module definition" do
    alias_line = "alias Beamtown.Runtime.ValCompiler, as: Greeter\n"
    source = alias_line <> "defmodule Greeter do\n  def v, do: 1\nend\n:done"
    assert {:ok, :done} = run("compiler-h/hijack", source)
    assert Code.ensure_loaded?(Beamtown.Vals.CompilerH.Hijack.Greeter)
    assert ValCompiler.prefix("a/b") == Beamtown.Vals.A.B
  end

  test "prepare_parts namespaces under any prefix" do
    assert {:ok, %{aliases: [alias_form], forms: [_module, _body]}} =
             ValCompiler.prepare_parts(Beamtown.Check.Val, "defmodule Hi do\nend\n:ok")

    assert Macro.to_string(alias_form) == "alias Beamtown.Check.Val.Hi"
  end

  test "unprefix strips the check prefix" do
    assert ValCompiler.unprefix("expected Beamtown.Check.Val.Hi to") == "expected Hi to"
  end
end
