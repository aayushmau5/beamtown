defmodule Beamtown.Runtime.Intellisense.Check do
  alias Beamtown.Runtime.ValCompiler
  alias Beamtown.Runtime.Intellisense.Symbols

  @prefix Beamtown.Check.Val
  @script Beamtown.Check.Val.Script
  @ignored ["redefining module"]
  @top_level [:defmodule, :alias, :import, :require]

  def run(source, timeout \\ 2_000) when is_binary(source) do
    %{"diagnostics" => diagnostics(source, timeout), "symbols" => symbols(source)}
  end

  defp symbols(source) do
    case Symbols.from_source(source) do
      {:ok, %{modules: modules}} -> Symbols.public(modules)
      :error -> []
    end
  end

  defp diagnostics(source, timeout) do
    case ValCompiler.prepare_parts(@prefix, source) do
      {:error, diagnostics} -> Enum.map(diagnostics, &encode/1)
      {:ok, %{aliases: aliases, forms: forms}} -> compile(aliases, forms, timeout)
    end
  end

  defp compile(aliases, forms, timeout) do
    {top, body} = Enum.split_with(forms, &top_level?/1)

    script_body =
      case body do
        [] ->
          quote(do: binding())

        _ ->
          last = [
            quote(do: last_value = unquote(List.last(body))),
            quote(do: {last_value, binding()})
          ]

          {:__block__, [], Enum.drop(body, -1) ++ last}
      end

    script =
      quote do
        defmodule unquote(@script) do
          def __check__ do
            unquote(script_body)
          end
        end
      end

    quoted = {:__block__, [], aliases ++ top ++ [script]}

    purge()
    device = spawn(&null_device/0)

    result =
      isolated(device, timeout, fn -> Code.with_diagnostics(fn -> evaluate(quoted) end) end)

    kill_processes(device)
    Process.exit(device, :kill)
    purge()

    case result do
      {:ok, {status, diagnostics}} -> to_diagnostics(status, diagnostics, root_names(aliases))
      _ -> []
    end
  end

  defp top_level?({name, _, _}) when name in @top_level, do: true
  defp top_level?(_form), do: false

  defp root_names(aliases) do
    for {:alias, _, [module]} <- aliases, do: module |> Module.split() |> List.last()
  end

  defp null_device do
    receive do
      {:io_request, from, reply_as, _request} ->
        send(from, {:io_reply, reply_as, :ok})
        null_device()

      :stop ->
        :ok
    end
  end

  defp evaluate(quoted) do
    Code.eval_quoted(quoted, [], file: "val.ex")
    :ok
  rescue
    error in [CompileError, SyntaxError, TokenMissingError, MismatchedDelimiterError] ->
      {:compile_failed, error}
  catch
    _kind, _reason -> :ok
  end

  defp isolated(device, timeout, fun) do
    parent = self()
    ref = make_ref()

    {pid, monitor} =
      spawn_monitor(fn ->
        Process.group_leader(self(), device)
        send(parent, {ref, fun.()})
      end)

    receive do
      {^ref, value} ->
        Process.demonitor(monitor, [:flush])
        {:ok, value}

      {:DOWN, ^monitor, :process, ^pid, _reason} ->
        :error
    after
      timeout ->
        Process.exit(pid, :kill)
        Process.demonitor(monitor, [:flush])
        :timeout
    end
  end

  defp to_diagnostics(status, diagnostics, roots) do
    found =
      for %{severity: severity, message: message} = diagnostic <- diagnostics,
          severity in [:error, :warning],
          not String.starts_with?(message, @ignored),
          not generated_alias?(message, roots),
          do: from_diagnostic(diagnostic)

    case status do
      {:compile_failed, error} ->
        if Enum.any?(found, &(&1["severity"] == "error")) do
          found
        else
          [
            encode(%{
              line: Map.get(error, :line) || 1,
              column: 1,
              severity: "error",
              message: Exception.message(error)
            })
            | found
          ]
        end

      :ok ->
        found
    end
  end

  defp generated_alias?(message, roots) do
    case Regex.run(~r/^unused alias (\w+)/, message) do
      [_, root] -> root in roots
      _ -> false
    end
  end

  defp from_diagnostic(%{position: position, message: message, severity: severity}) do
    {line, column} = position(position)
    encode(%{line: line, column: column, severity: Atom.to_string(severity), message: message})
  end

  defp position({{line, column}, _end}), do: {line, column}
  defp position({line, column}), do: {line, column}
  defp position(line) when is_integer(line), do: {line, 1}
  defp position(_position), do: {1, 1}

  defp encode(diagnostic) do
    %{
      "line" => diagnostic.line,
      "column" => max(diagnostic.column, 1),
      "severity" => diagnostic.severity,
      "message" => clean(diagnostic.message)
    }
  end

  defp clean(message) do
    message
    |> ValCompiler.unprefix()
    |> String.replace(~r/ \(expected Script to define[^)]*\)/, "")
  end

  defp kill_processes(device) do
    for pid <- Process.list(),
        pid != device,
        Process.info(pid, :group_leader) == {:group_leader, device},
        do: Process.exit(pid, :kill)
  end

  defp purge do
    for {module, _} <- :code.all_loaded(),
        String.starts_with?(Atom.to_string(module), "Elixir.Beamtown.Check.") do
      :code.purge(module)
      :code.delete(module)
      :code.purge(module)
    end
  end
end
