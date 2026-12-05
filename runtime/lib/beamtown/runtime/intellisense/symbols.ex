defmodule Beamtown.Runtime.Intellisense.Symbols do
  @defs [:def, :defp, :defmacro, :defmacrop, :defdelegate]
  @type_attrs [:type, :typep, :opaque, :callback]

  def empty, do: %{modules: [], aliases: %{}}

  def from_source(source) when is_binary(source) do
    case Code.string_to_quoted(source) do
      {:ok, ast} -> {:ok, %{modules: modules(forms(ast), nil), aliases: aliases(ast)}}
      {:error, _} -> :error
    end
  rescue
    _error -> :error
  end

  def public(modules) do
    for module <- modules do
      functions =
        for function <- module["functions"],
            not function["private"],
            do: Map.delete(function, "private")

      %{module | "functions" => functions}
    end
  end

  def find_module(symbols, name), do: Enum.find(symbols.modules, &(&1["name"] == name))

  def resolve(symbols, name) do
    if find_module(symbols, name) do
      name
    else
      [first | rest] = String.split(name, ".")

      case Map.fetch(symbols.aliases, first) do
        {:ok, full} -> Enum.join([full | rest], ".")
        :error -> name
      end
    end
  end

  defp forms({:__block__, _, forms}), do: forms
  defp forms(nil), do: []
  defp forms(form), do: [form]

  defp modules(forms, parent) do
    Enum.flat_map(forms, fn
      {:defmodule, _, [{:__aliases__, _, parts}, [do: body]]} ->
        if Enum.all?(parts, &is_atom/1) do
          name = join(parent, Enum.map_join(parts, ".", &Atom.to_string/1))
          body_forms = forms(body)

          module = %{
            "name" => name,
            "doc" => moduledoc(body_forms),
            "functions" => functions(body_forms)
          }

          [module | modules(body_forms, name)]
        else
          []
        end

      _ ->
        []
    end)
  end

  defp join(nil, name), do: name
  defp join(parent, name), do: parent <> "." <> name

  defp moduledoc(forms) do
    Enum.find_value(forms, "", fn
      {:@, _, [{:moduledoc, _, [doc]}]} -> text(doc)
      _ -> nil
    end)
  end

  defp functions(forms) do
    specs = collect_specs(forms)

    {entries, _pending} =
      Enum.reduce(forms, {[], fresh()}, fn
        {:@, _, [{:doc, _, [false]}]}, {acc, pending} ->
          {acc, %{pending | hidden: true}}

        {:@, _, [{:doc, _, [doc]}]}, {acc, pending} ->
          {acc, %{pending | doc: text(doc)}}

        {:@, _, [{attr, _, _}]}, {acc, _pending} when attr in @type_attrs ->
          {acc, fresh()}

        {kind, _, [head | _]}, {acc, pending} when kind in @defs ->
          {merge(acc, entry(kind, head, pending)), fresh()}

        _form, state ->
          state
      end)

    entries
    |> Enum.reject(& &1["hidden"])
    |> Enum.map(fn function ->
      function
      |> Map.delete("hidden")
      |> Map.put("specs", Map.get(specs, {function["name"], function["arity"]}, []))
    end)
  end

  defp merge(acc, []), do: acc

  defp merge(acc, [entry]) do
    key = {entry["name"], entry["arity"]}

    if Enum.any?(acc, &({&1["name"], &1["arity"]} == key)) do
      Enum.map(acc, fn
        %{"name" => name, "arity" => arity, "doc" => ""} = existing
        when {name, arity} == key ->
          %{existing | "doc" => entry["doc"]}

        existing ->
          existing
      end)
    else
      acc ++ [entry]
    end
  end

  defp collect_specs(forms) do
    Enum.reduce(forms, %{}, fn
      {:@, _, [{:spec, _, [spec]}]}, acc ->
        case spec_key(spec) do
          {:ok, key} ->
            Map.update(
              acc,
              key,
              ["@spec " <> Macro.to_string(spec)],
              &(&1 ++ ["@spec " <> Macro.to_string(spec)])
            )

          :error ->
            acc
        end

      _form, acc ->
        acc
    end)
  end

  defp spec_key({:when, _, [spec | _]}), do: spec_key(spec)

  defp spec_key({:"::", _, [head | _]}) do
    case name_and_args(head) do
      {name, args} -> {:ok, {Atom.to_string(name), length(args)}}
      :error -> :error
    end
  end

  defp spec_key(_spec), do: :error

  defp fresh, do: %{doc: "", hidden: false}

  defp entry(kind, head, pending) do
    case name_and_args(head) do
      {name, args} ->
        [
          %{
            "name" => Atom.to_string(name),
            "arity" => length(args),
            "defaults" => Enum.count(args, &match?({:\\, _, _}, &1)),
            "kind" => if(kind in [:defmacro, :defmacrop], do: "macro", else: "function"),
            "private" => kind in [:defp, :defmacrop],
            "signature" => "#{name}(#{Enum.map_join(args, ", ", &Macro.to_string/1)})",
            "doc" => pending.doc,
            "specs" => [],
            "hidden" => pending.hidden
          }
        ]

      :error ->
        []
    end
  end

  defp name_and_args({:when, _, [head | _]}), do: name_and_args(head)
  defp name_and_args({name, _, args}) when is_atom(name) and is_list(args), do: {name, args}
  defp name_and_args({name, _, context}) when is_atom(name) and is_atom(context), do: {name, []}
  defp name_and_args(_head), do: :error

  defp text(doc) when is_binary(doc), do: doc

  defp text({sigil, _, [{:<<>>, _, [doc]}, _]})
       when sigil in [:sigil_S, :sigil_s] and is_binary(doc),
       do: doc

  defp text(_doc), do: ""

  def aliases(ast) do
    {_ast, acc} =
      Macro.prewalk(ast, %{}, fn
        {:alias, _, [{{:., _, [{:__aliases__, _, base}, :{}]}, _, items}]} = node, acc ->
          acc =
            Enum.reduce(items, acc, fn
              {:__aliases__, _, parts}, acc -> put_alias(acc, base ++ parts, List.last(parts))
              _item, acc -> acc
            end)

          {node, acc}

        {:alias, _, [{:__aliases__, _, parts} | rest]} = node, acc ->
          {node, put_alias(acc, parts, alias_name(parts, rest))}

        node, acc ->
          {node, acc}
      end)

    acc
  end

  defp alias_name(parts, [opts]) when is_list(opts) do
    case Keyword.get(opts, :as) do
      {:__aliases__, _, [as]} -> as
      _other -> List.last(parts)
    end
  end

  defp alias_name(parts, _rest), do: List.last(parts)

  defp put_alias(acc, parts, as) do
    if Enum.all?(parts, &is_atom/1) and is_atom(as) do
      Map.put(acc, Atom.to_string(as), Enum.map_join(parts, ".", &Atom.to_string/1))
    else
      acc
    end
  end
end
