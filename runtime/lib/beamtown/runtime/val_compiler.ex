defmodule Beamtown.Runtime.ValCompiler do
  @file_name "val.ex"

  # <handle>/<val> -> Beamtown.Vals.<handle*>.<val*>
  # * -> - replaced by _, and camel-cased
  # "my-handle/my_val" -> Beamtown.Vals.MyHandle.MyVal
  def prefix(key) do
    parts =
      key
      |> String.split("/")
      |> Enum.map(fn part -> part |> String.replace("-", "_") |> Macro.camelize() end)

    Module.concat([Beamtown.Vals | parts])
  end

  def unprefix(text) when is_binary(text) do
    Regex.replace(
      ~r/Beamtown\.(?:Vals\.[A-Z][A-Za-z0-9_]*\.[A-Z][A-Za-z0-9_]*|Check\.Val)\./,
      text,
      ""
    )
  end

  def prepare(key, source) do
    with {:ok, %{aliases: aliases, forms: forms}} <- prepare_parts(prefix(key), source) do
      {:ok, {:__block__, [], aliases ++ forms}}
    end
  end

  def prepare_parts(prefix, source) do
    with {:ok, ast} <- parse(source),
         :ok <- check_modules(ast),
         {:ok, roots} <- module_roots(ast) do
      aliases = for root <- roots, do: quote(do: alias(unquote(Module.concat(prefix, root))))
      {:ok, %{aliases: aliases, forms: Enum.map(forms(ast), &namespace(&1, prefix))}}
    end
  end

  def eval(quoted, prefix) do
    {result, diagnostics} =
      Code.with_diagnostics(fn ->
        try do
          {value, _binding} = Code.eval_quoted(quoted, [], file: @file_name)
          {:ok, value}
        rescue
          error in [CompileError, SyntaxError, TokenMissingError, MismatchedDelimiterError] ->
            {:compile_failed, error}
        catch
          kind, reason -> {:exception, kind, reason, __STACKTRACE__}
        end
      end)

    case result do
      {:ok, value} ->
        {:ok, value}

      {:compile_failed, error} ->
        {:compile_error, compile_diagnostics(diagnostics, error)}

      {:exception, kind, reason, stacktrace} ->
        trimmed = Enum.filter(stacktrace, &val_frame?(&1, prefix))

        {:exception, unprefix(Exception.format_banner(kind, reason, stacktrace)),
         unprefix(Exception.format_stacktrace(trimmed))}
    end
  end

  defp parse(source) do
    case Code.string_to_quoted(source, columns: true, file: @file_name) do
      {:ok, ast} ->
        {:ok, ast}

      {:error, {meta, message, token}} ->
        {:error,
         [diagnostic(meta[:line] || 1, meta[:column] || 1, message_text(message) <> token)]}
    end
  end

  defp forms({:__block__, _, forms}), do: forms
  defp forms(form), do: [form]

  defp namespace({:defmodule, meta, [{:__aliases__, alias_meta, [root | rest]}, body]}, prefix) do
    {:defmodule, meta, [{:__aliases__, alias_meta, [Module.concat(prefix, root) | rest]}, body]}
  end

  defp namespace(form, _prefix), do: form

  defp check_modules(ast) do
    Enum.find_value(forms(ast), :ok, fn
      {:defmodule, _, [_name, _body]} = form -> error_or_nil(check(form, true))
      form -> error_or_nil(check(form, false))
    end)
  end

  defp error_or_nil(:ok), do: nil
  defp error_or_nil(error), do: error

  defp check({:quote, _, _}, _nested_ok), do: :ok

  defp check({:defmodule, meta, [name, body]}, nested_ok) do
    cond do
      not plain_alias?(name) ->
        {:error, [diagnostic(meta[:line] || 1, meta[:column] || 1, bad_name_message(name))]}

      not nested_ok ->
        message = "defmodule must be at the top level or inside another module"
        {:error, [diagnostic(meta[:line] || 1, meta[:column] || 1, message)]}

      true ->
        check(body, true)
    end
  end

  defp check({form, _, args}, nested_ok) when is_list(args) do
    check_all([form | args], nested_ok)
  end

  defp check({left, right}, nested_ok), do: check_all([left, right], nested_ok)
  defp check(list, nested_ok) when is_list(list), do: check_all(list, nested_ok)
  defp check(_other, _nested_ok), do: :ok

  defp check_all(items, nested_ok) do
    Enum.find_value(items, :ok, fn item -> error_or_nil(check(item, nested_ok)) end)
  end

  defp plain_alias?({:__aliases__, _, [root | _]}), do: is_atom(root) and root != :"Elixir"
  defp plain_alias?(_), do: false

  defp bad_name_message(name) do
    "module names must be a plain alias like Greeter, got: #{Macro.to_string(name)}"
  end

  defp module_roots(ast) do
    ast
    |> forms()
    |> Enum.reduce_while({:ok, []}, fn
      {:defmodule, _, [{:__aliases__, _, [root | _]}, _]}, {:ok, acc}
      when is_atom(root) and root != :"Elixir" ->
        {:cont, {:ok, [root | acc]}}

      {:defmodule, meta, [name, _]}, _acc ->
        {:halt,
         {:error, [diagnostic(meta[:line] || 1, meta[:column] || 1, bad_name_message(name))]}}

      _other, acc ->
        {:cont, acc}
    end)
    |> case do
      {:ok, roots} -> {:ok, roots |> Enum.reverse() |> Enum.uniq()}
      error -> error
    end
  end

  defp compile_diagnostics(diagnostics, error) do
    case for(%{severity: :error} = d <- diagnostics, do: from_diagnostic(d)) do
      [] -> [diagnostic(Map.get(error, :line) || 1, 1, Exception.message(error))]
      list -> list
    end
  end

  defp from_diagnostic(%{position: position, message: message}) do
    {line, column} = position(position)
    diagnostic(line, column, message)
  end

  defp position({{line, column}, _end}), do: {line, column}
  defp position({line, column}), do: {line, column}
  defp position(line) when is_integer(line), do: {line, 1}
  defp position(_), do: {1, 1}

  defp val_frame?({module, _fun, _arity, location}, prefix) do
    Keyword.get(location, :file) == ~c"#{@file_name}" or
      String.starts_with?(Atom.to_string(module), Atom.to_string(prefix) <> ".")
  end

  defp val_frame?(_frame, _prefix), do: false

  defp message_text(message) when is_binary(message), do: message
  defp message_text({prefix, suffix}), do: prefix <> suffix

  defp diagnostic(line, column, message) do
    %{line: line, column: max(column, 1), severity: "error", message: unprefix(message)}
  end
end
