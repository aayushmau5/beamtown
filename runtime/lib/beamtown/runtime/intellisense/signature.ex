defmodule Beamtown.Runtime.Intellisense.Signature do
  alias Beamtown.Runtime.Intellisense.{Cursor, Symbols, Variables}

  @not_calls [
    :__block__,
    :__aliases__,
    :__cursor__,
    :fn,
    :->,
    :case,
    :cond,
    :with,
    :for,
    :receive,
    :try,
    :def,
    :defp,
    :defmacro,
    :defmacrop,
    :defmodule,
    :{},
    :%{},
    :%,
    :<<>>,
    :quote,
    :unquote,
    :=,
    :when,
    :"::",
    :^,
    :@,
    :&,
    :alias,
    :import,
    :require,
    :use,
    :|>,
    :.
  ]

  def signature(source, line, column, symbols) do
    before = Cursor.before(source, line, column)

    with {:ok, ast} <- Code.Fragment.container_cursor_to_quoted(before),
         {callee, args, index, piped} <- find(ast, nil, false),
         {:ok, module, name} <- target(callee, before, with_aliases(symbols, ast)) do
      offset = if piped, do: 1, else: 0

      %{
        "found" => true,
        "module" => module,
        "name" => name,
        "arity" => length(args) + offset,
        "active_arg" => index + offset
      }
    else
      _ -> %{"found" => false}
    end
  end

  defp with_aliases(symbols, ast) do
    %{symbols | aliases: Map.merge(symbols.aliases, Symbols.aliases(ast))}
  end

  defp find({:__cursor__, _, _}, best, _piped), do: best

  defp find({:|>, _, [left, right]}, best, _piped) do
    if cursor?(left), do: find(left, best, false), else: find(right, best, true)
  end

  defp find({kind, _, [head | rest]}, best, _piped)
       when kind in [:def, :defp, :defmacro, :defmacrop] do
    if cursor?(head), do: best, else: find_into(rest, best)
  end

  defp find({callee, _, args}, best, piped) when is_list(args) do
    case Enum.find_index(args, &cursor?/1) do
      nil ->
        if cursor?(callee), do: find(callee, best, false), else: best

      index ->
        best = if call?(callee, args), do: {callee, args, index, piped}, else: best
        find(Enum.at(args, index), best, false)
    end
  end

  defp find({left, right}, best, _piped), do: find_into([left, right], best)
  defp find(list, best, _piped) when is_list(list), do: find_into(list, best)
  defp find(_node, best, _piped), do: best

  defp find_into(nodes, best) do
    case Enum.find(nodes, &cursor?/1) do
      nil -> best
      node -> find(node, best, false)
    end
  end

  defp call?({:., _, [{:__aliases__, _, parts}, name]}, _args) when is_atom(name),
    do: Enum.all?(parts, &is_atom/1) and identifier?(name)

  defp call?({:., _, [module, name]}, _args) when is_atom(module) and is_atom(name),
    do: identifier?(name)

  defp call?(name, args) when is_atom(name),
    do: name not in @not_calls and not Macro.operator?(name, length(args))

  defp call?(_callee, _args), do: false

  defp identifier?(name),
    do: Regex.match?(~r/^[A-Za-z_][A-Za-z0-9_]*[?!]?$/, Atom.to_string(name))

  defp target({:., _, [{:__aliases__, _, parts}, name]}, _before, symbols) do
    {:ok, Symbols.resolve(symbols, Enum.map_join(parts, ".", &Atom.to_string/1)),
     Atom.to_string(name)}
  end

  defp target({:., _, [module, name]}, _before, _symbols) when is_atom(module) do
    {:ok, Atom.to_string(module), Atom.to_string(name)}
  end

  defp target(name, before, symbols) when is_atom(name) do
    name = Atom.to_string(name)
    module = Variables.scope(before).module

    case module && Symbols.find_module(symbols, module) do
      %{"functions" => functions} ->
        if Enum.any?(functions, &(&1["name"] == name)),
          do: {:ok, module, name},
          else: {:ok, "Kernel", name}

      _ ->
        {:ok, "Kernel", name}
    end
  end

  defp cursor?(ast) do
    {_ast, found} =
      Macro.prewalk(ast, false, fn
        {:__cursor__, _, _} = node, _acc -> {node, true}
        node, acc -> {node, acc}
      end)

    found
  end
end
