defmodule Mix.Tasks.Beamtown.DocsIndex do
  use Mix.Task

  @shortdoc "Writes the editor's docs index as JSON"
  @apps [:elixir, :logger, :popcorn]

  @impl Mix.Task
  def run(args) do
    {opts, _} = OptionParser.parse!(args, strict: [out: :string])
    out = Keyword.fetch!(opts, :out)
    Mix.Task.run("compile")

    json = @apps |> build() |> JSON.encode!()
    File.mkdir_p!(Path.dirname(out))
    File.write!(out, json)
    File.write!(out <> ".gz", :zlib.gzip(json))
  end

  def build(apps) do
    modules =
      apps
      |> Enum.flat_map(&app_modules/1)
      |> Enum.map(&{inspect(&1), module_entry(&1)})
      |> Enum.reject(fn {name, entry} ->
        is_nil(entry) or String.starts_with?(name, ["Mix.", ":"])
      end)
      |> Map.new()

    %{"elixir" => System.version(), "modules" => modules}
  end

  defp app_modules(app) do
    Application.load(app)

    case :application.get_key(app, :modules) do
      {:ok, modules} -> modules
      :undefined -> []
    end
  end

  defp module_entry(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, _, _, doc, _, entries} when doc != :hidden ->
        specs = specs(module)

        functions =
          entries
          |> Enum.map(&function_entry(&1, specs))
          |> Enum.reject(&is_nil/1)

        %{"doc" => text(doc), "functions" => functions}

      _ ->
        nil
    end
  end

  defp function_entry({{kind, name, arity}, _anno, signature, doc, meta}, specs)
       when kind in [:function, :macro] and (doc != :hidden or is_map_key(meta, :deprecated)) do
    %{
      "name" => Atom.to_string(name),
      "arity" => arity,
      "defaults" => Map.get(meta, :defaults, 0),
      "kind" => Atom.to_string(kind),
      "signature" => List.first(signature) || "#{name}/#{arity}",
      "doc" => text(doc),
      "specs" => Map.get(specs, {name, arity}, []),
      "deprecated" => to_string(Map.get(meta, :deprecated, "")),
      "since" => to_string(Map.get(meta, :since, ""))
    }
  end

  defp function_entry(_entry, _specs), do: nil

  defp specs(module) do
    case Code.Typespec.fetch_specs(module) do
      {:ok, specs} ->
        Map.new(specs, fn {{name, arity}, list} ->
          {{name, arity},
           Enum.map(list, &("@spec " <> Macro.to_string(Code.Typespec.spec_to_quoted(name, &1))))}
        end)

      :error ->
        %{}
    end
  end

  defp text(%{"en" => doc}), do: doc
  defp text(_), do: ""
end
