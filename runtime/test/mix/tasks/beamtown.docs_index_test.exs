defmodule Mix.Tasks.Beamtown.DocsIndexTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Beamtown.DocsIndex

  test "indexes Elixir and Popcorn docs with signatures and specs" do
    %{"elixir" => version, "modules" => modules} = DocsIndex.build([:elixir, :popcorn])

    assert version == System.version()
    map = Enum.find(modules["Enum"]["functions"], &(&1["name"] == "map" and &1["arity"] == 2))
    assert map["kind"] == "function"
    assert map["signature"] == "map(enumerable, fun)"
    assert map["specs"] == ["@spec map(t(), (element() -> any())) :: list()"]
    assert map["doc"] =~ "Returns a list"
    assert modules["Popcorn.JS"]["doc"] =~ "JavaScript"
    refute Map.has_key?(modules, "Code.Formatter")
    refute Enum.any?(Map.keys(modules), &String.starts_with?(&1, "Mix."))
  end

  test "marks deprecated functions" do
    %{"modules" => modules} = DocsIndex.build([:elixir])
    ljust = Enum.find(modules["String"]["functions"], &(&1["name"] == "ljust"))
    assert ljust["deprecated"] =~ "pad_trailing"
  end

  test "writes json and gzip files" do
    dir = Path.join(System.tmp_dir!(), "beamtown-docs-#{System.unique_integer([:positive])}")
    out = Path.join(dir, "index.json")

    DocsIndex.run(["--out", out])

    assert %{"modules" => %{"Enum" => _}} = out |> File.read!() |> JSON.decode!()
    assert File.exists?(out <> ".gz")
    File.rm_rf!(dir)
  end
end
