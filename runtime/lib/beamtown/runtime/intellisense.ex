defmodule Beamtown.Runtime.Intellisense do
  use GenServer

  alias Beamtown.Runtime.Intellisense.{Check, Complete, Signature, Symbols}

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: :intellisense)

  @impl true
  def init(nil), do: {:ok, %{symbols: Symbols.empty(), check: nil, pending: nil}}

  @impl true
  def handle_call([kind, source, line, column], _from, state)
      when kind in ["complete", "signature"] and is_binary(source) and is_integer(line) and
             is_integer(column) and line > 0 and column > 0 do
    symbols = current(source, state)

    reply =
      try do
        case kind do
          "complete" -> Complete.complete(source, line, column, symbols)
          "signature" -> Signature.signature(source, line, column, symbols)
        end
      rescue
        _ -> %{"error" => "bad request"}
      catch
        _kind, _reason -> %{"error" => "bad request"}
      end

    {:reply, reply, %{state | symbols: symbols}}
  end

  def handle_call(["symbols", source], _from, state) when is_binary(source) do
    symbols = current(source, state)

    {:reply, %{"diagnostics" => [], "symbols" => Symbols.public(symbols.modules)},
     %{state | symbols: symbols}}
  end

  def handle_call(["check", source], from, state) when is_binary(source) do
    state = %{state | symbols: current(source, state)}

    case state.check do
      nil ->
        {:noreply, start_check(state, from, source)}

      _running ->
        if state.pending, do: GenServer.reply(elem(state.pending, 0), %{"stale" => true})
        {:noreply, %{state | pending: {from, source}}}
    end
  end

  def handle_call(_request, _from, state), do: {:reply, %{"error" => "bad request"}, state}

  @impl true
  def handle_info(
        {:DOWN, ref, :process, _pid, reason},
        %{check: {_pid_running, ref, from}} = state
      ) do
    if reason != :normal, do: GenServer.reply(from, %{"error" => "check failed"})

    case state.pending do
      nil -> {:noreply, %{state | check: nil}}
      {from, source} -> {:noreply, start_check(%{state | check: nil, pending: nil}, from, source)}
    end
  end

  def handle_info(_message, state), do: {:noreply, state}

  defp start_check(state, from, source) do
    {pid, ref} = spawn_monitor(fn -> GenServer.reply(from, Check.run(source)) end)
    %{state | check: {pid, ref, from}}
  end

  defp current(source, state) do
    case Symbols.from_source(source) do
      {:ok, symbols} -> symbols
      :error -> state.symbols
    end
  end
end
