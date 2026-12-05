defmodule Beamtown.Runtime.Intellisense.Variables do
  @defs [:def, :defp, :defmacro, :defmacrop]

  def scope(text) do
    case Code.Fragment.container_cursor_to_quoted(text) do
      {:ok, ast} ->
        acc = walk(ast, %{vars: [], module: nil})
        %{acc | vars: acc.vars |> Enum.uniq() |> Enum.sort()}

      _ ->
        %{vars: [], module: nil}
    end
  end

  defp walk({:__cursor__, _, _}, acc), do: acc

  defp walk({:__block__, _, forms}, acc) when is_list(forms) do
    {before, rest} = Enum.split_while(forms, &(not cursor?(&1)))
    acc = Enum.reduce(before, acc, &bind_form/2)

    case rest do
      [target | _] -> walk(target, acc)
      [] -> acc
    end
  end

  defp walk({:defmodule, _, [{:__aliases__, _, parts}, [do: body]]}, acc) do
    name = Enum.map_join(parts, ".", &to_string/1)
    walk(body, %{vars: [], module: join(acc.module, name)})
  end

  defp walk({kind, _, [head, [do: body]]}, acc) when kind in @defs do
    if cursor?(body), do: walk(body, %{acc | vars: pattern_vars(head_args(head))}), else: acc
  end

  defp walk({:->, _, [patterns, body]}, acc) do
    if cursor?(body), do: walk(body, add(acc, pattern_vars(strip_when(patterns)))), else: acc
  end

  defp walk({form, _, args}, acc) when form in [:with, :for] and is_list(args) do
    {before, rest} = Enum.split_while(args, &(not cursor?(&1)))
    bound = Enum.reduce(before, acc, &bind_clause/2)

    case rest do
      [target | _] -> walk(target, if(in_else?(target), do: acc, else: bound))
      [] -> bound
    end
  end

  defp walk({callee, _, args}, acc) when is_list(args), do: walk_into([callee | args], acc)
  defp walk({left, right}, acc), do: walk_into([left, right], acc)
  defp walk(list, acc) when is_list(list), do: walk_into(list, acc)
  defp walk(_node, acc), do: acc

  defp walk_into(nodes, acc) do
    case Enum.find(nodes, &cursor?/1) do
      nil -> acc
      node -> walk(node, acc)
    end
  end

  defp bind_form({:=, _, [left, {:=, _, _} = right]}, acc),
    do: bind_form(right, add(acc, pattern_vars(left)))

  defp bind_form({:=, _, [left, _right]}, acc), do: add(acc, pattern_vars(left))
  defp bind_form(_form, acc), do: acc

  defp in_else?(target) when is_list(target) do
    case Enum.find(target, &match?({:else, _}, &1)) do
      {:else, clauses} -> cursor?(clauses)
      nil -> false
    end
  end

  defp in_else?(_target), do: false

  defp bind_clause({:<-, _, [left, _right]}, acc), do: add(acc, pattern_vars(strip_when([left])))
  defp bind_clause({:=, _, [left, _right]}, acc), do: add(acc, pattern_vars(left))
  defp bind_clause(_clause, acc), do: acc

  defp head_args({:when, _, [head | _]}), do: head_args(head)
  defp head_args({_name, _, args}) when is_list(args), do: args
  defp head_args(_head), do: []

  defp strip_when([{:when, _, args}]), do: Enum.drop(args, -1)
  defp strip_when(patterns), do: patterns

  defp pattern_vars(ast) do
    {_ast, vars} =
      Macro.prewalk(ast, [], fn
        {:^, _, _}, acc ->
          {:pinned, acc}

        {:"::", _, [left, _type]}, acc ->
          {:typed, pattern_vars(left) ++ acc}

        {name, _, context} = node, acc when is_atom(name) and is_atom(context) ->
          string = Atom.to_string(name)
          {node, if(String.starts_with?(string, "_"), do: acc, else: [string | acc])}

        node, acc ->
          {node, acc}
      end)

    vars
  end

  defp add(acc, names), do: %{acc | vars: acc.vars ++ names}

  defp join(nil, name), do: name
  defp join(parent, name), do: parent <> "." <> name

  defp cursor?(ast) do
    {_ast, found} =
      Macro.prewalk(ast, false, fn
        {:__cursor__, _, _} = node, _acc -> {node, true}
        node, acc -> {node, acc}
      end)

    found
  end
end
