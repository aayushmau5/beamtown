defmodule Beamtown.Runtime.Intellisense.Complete do
  alias Beamtown.Runtime.Intellisense.{Cursor, Symbols, Variables}

  @limit 200
  @name ~r/^[a-z_][a-zA-Z0-9_]*[?!]?$/

  def complete(source, line, column, symbols) do
    before = Cursor.before(source, line, column)

    case Code.Fragment.cursor_context(before) do
      {:alias, hint} ->
        aliases(List.to_string(hint), symbols)

      {:dot, {:alias, module}, hint} ->
        remote(Symbols.resolve(symbols, List.to_string(module)), List.to_string(hint), symbols)

      {:dot, {:unquoted_atom, module}, hint} ->
        erlang_remote(List.to_string(module), List.to_string(hint))

      {:local_or_var, hint} ->
        locals(before, List.to_string(hint), symbols)

      {:unquoted_atom, hint} ->
        erlang_modules(List.to_string(hint))

      _ ->
        []
    end
    |> Enum.take(@limit)
  end

  defp aliases(hint, symbols) do
    base = base(hint)

    (Enum.map(symbols.modules, & &1["name"]) ++ Map.keys(symbols.aliases) ++ elixir_modules())
    |> Enum.filter(&String.starts_with?(&1, hint))
    |> Enum.map(&(&1 |> String.replace_prefix(base, "") |> String.split(".") |> hd()))
    |> Enum.uniq()
    |> Enum.sort()
    |> Enum.map(fn label ->
      %{
        "label" => label,
        "kind" => "module",
        "module" => Symbols.resolve(symbols, base <> label),
        "name" => label,
        "arities" => []
      }
    end)
  end

  defp base(hint) do
    case hint |> String.split(".") |> Enum.drop(-1) do
      [] -> ""
      parts -> Enum.join(parts, ".") <> "."
    end
  end

  defp remote(module, hint, symbols) do
    case Symbols.find_module(symbols, module) do
      %{"functions" => functions} ->
        functions
        |> Enum.reject(& &1["private"])
        |> Enum.flat_map(fn function ->
          for arity <- (function["arity"] - function["defaults"])..function["arity"]//1,
              do: %{"name" => function["name"], "arity" => arity, "kind" => function["kind"]}
        end)
        |> group(module, hint)

      nil ->
        elixir_functions(module, hint)
    end
  end

  defp elixir_functions(module, hint) do
    with true <- module in elixir_modules(),
         mod = String.to_atom("Elixir." <> module),
         {:module, _} <- Code.ensure_loaded(mod),
         true <- function_exported?(mod, :__info__, 1) do
      functions =
        for {name, arity} <- mod.__info__(:functions), do: entry(name, arity, "function")

      macros = for {name, arity} <- mod.__info__(:macros), do: entry(name, arity, "macro")
      group(functions ++ macros, module, hint)
    else
      _ -> []
    end
  end

  defp erlang_remote(module, hint) do
    with true <- module in erlang_modules(),
         mod = String.to_atom(module),
         {:module, _} <- Code.ensure_loaded(mod) do
      mod.module_info(:exports)
      |> Enum.reject(fn {name, _arity} -> name == :module_info end)
      |> Enum.map(fn {name, arity} -> entry(name, arity, "function") end)
      |> group(module, hint)
    else
      _ -> []
    end
  end

  defp erlang_modules(hint) do
    erlang_modules()
    |> Enum.filter(&String.starts_with?(&1, hint))
    |> Enum.sort()
    |> Enum.map(
      &%{"label" => &1, "kind" => "module", "module" => &1, "name" => &1, "arities" => []}
    )
  end

  defp locals(before, hint, symbols) do
    scope = Variables.scope(binary_part(before, 0, byte_size(before) - byte_size(hint)))

    variables =
      scope.vars
      |> Enum.filter(&String.starts_with?(&1, hint))
      |> Enum.map(&%{"label" => &1, "kind" => "variable", "name" => &1, "arities" => []})

    own =
      case scope.module && Symbols.find_module(symbols, scope.module) do
        %{"functions" => functions} ->
          functions
          |> Enum.map(&%{"name" => &1["name"], "arity" => &1["arity"], "kind" => &1["kind"]})
          |> group(scope.module, hint)

        _ ->
          []
      end

    variables ++
      own ++ elixir_functions("Kernel", hint) ++ elixir_functions("Kernel.SpecialForms", hint)
  end

  defp entry(name, arity, kind),
    do: %{"name" => Atom.to_string(name), "arity" => arity, "kind" => kind}

  defp group(entries, module, hint) do
    entries
    |> Enum.filter(&(String.starts_with?(&1["name"], hint) and Regex.match?(@name, &1["name"])))
    |> Enum.reject(&String.starts_with?(&1["name"], "__"))
    |> Enum.group_by(&{&1["name"], &1["kind"]}, & &1["arity"])
    |> Enum.map(fn {{name, kind}, arities} ->
      %{
        "label" => name,
        "kind" => kind,
        "module" => module,
        "name" => name,
        "arities" => arities |> Enum.uniq() |> Enum.sort()
      }
    end)
    |> Enum.sort_by(& &1["name"])
  end

  defp elixir_modules do
    cached(:elixir_modules, fn ->
      available()
      |> Enum.filter(&String.starts_with?(&1, "Elixir."))
      |> Enum.map(&String.replace_prefix(&1, "Elixir.", ""))
      |> Enum.reject(&(&1 == "Beamtown" or String.starts_with?(&1, ["Beamtown.", "Mix.Tasks."])))
    end)
  end

  defp erlang_modules do
    cached(:erlang_modules, fn ->
      Enum.reject(available(), &String.starts_with?(&1, "Elixir."))
    end)
  end

  defp available,
    do: for({name, _file, _loaded} <- :code.all_available(), do: List.to_string(name))

  defp cached(key, fun) do
    case :persistent_term.get({__MODULE__, key}, nil) do
      nil ->
        value = fun.()
        :persistent_term.put({__MODULE__, key}, value)
        value

      value ->
        value
    end
  end
end
