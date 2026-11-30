defmodule Beamtown.Runtime.Runner do
  use GenServer

  alias Beamtown.Runtime.{Output, Page, ValCompiler, ValSupervisor}

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: :runner)

  @impl true
  def init(nil) do
    for {_, pid, _, _} <- DynamicSupervisor.which_children(Beamtown.Runtime.Runs) do
      DynamicSupervisor.terminate_child(Beamtown.Runtime.Runs, pid)
    end

    kill_val_processes()
    {:ok, %{run: nil, status: "idle", processes: 0}}
  end

  @impl true
  def handle_call(["run", key, source], _from, state) do
    state = stop_run(state)
    purge(ValCompiler.prefix(key))

    case ValCompiler.prepare(key, source) do
      {:ok, quoted} ->
        {:reply, "ok", start_run(state, key, quoted)}

      {:error, diagnostics} ->
        Page.send(%{type: "compile_error", diagnostics: diagnostics})
        {:reply, "ok", report(state, "idle", 0)}
    end
  end

  def handle_call(["stop"], _from, state) do
    {:reply, "ok", state |> stop_run() |> report("idle", 0)}
  end

  def handle_call(["status"], _from, state) do
    {:reply, %{"status" => state.status, "processes" => state.processes}, state}
  end

  @impl true
  def handle_info({:run_result, ref, result}, %{run: %{ref: ref}} = state) do
    send_result(result)
    {:noreply, state}
  end

  def handle_info({:run_status, ref, count}, %{run: %{ref: ref}} = state) do
    status = if count > 0, do: "running", else: "idle"
    {:noreply, report(state, status, count)}
  end

  def handle_info({:DOWN, mon, :process, _pid, reason}, %{run: %{mon: mon}} = state) do
    if reason == :normal or reason == :shutdown or match?({:shutdown, _}, reason) do
      {:noreply, state}
    else
      Page.send(%{
        type: "exception",
        message: Exception.format_banner(:exit, reason),
        stacktrace: ""
      })

      {:noreply, report(state, "idle", 0)}
    end
  end

  def handle_info(_message, state), do: {:noreply, state}

  defp start_run(state, key, quoted) do
    prefix = ValCompiler.prefix(key)
    ref = make_ref()
    runner = self()
    {:ok, sup} = DynamicSupervisor.start_child(Beamtown.Runtime.Runs, ValSupervisor)

    script = fn -> run_script(runner, ref, sup, quoted, prefix) end

    {:ok, task} =
      DynamicSupervisor.start_child(sup, %{
        id: :script,
        start: {Task, :start_link, [script]},
        restart: :temporary,
        shutdown: 1_000
      })

    mon = Process.monitor(task)
    %{report(state, "running", 0) | run: %{ref: ref, sup: sup, prefix: prefix, mon: mon}}
  end

  defp stop_run(%{run: nil} = state), do: state

  defp stop_run(%{run: %{sup: sup, prefix: prefix}} = state) do
    DynamicSupervisor.terminate_child(Beamtown.Runtime.Runs, sup)
    kill_val_processes()
    purge(prefix)
    %{state | run: nil}
  end

  # the main guy. runs inside a Task which is itself a child of Dynamic Supervisor(ValSupervisor)
  defp run_script(runner, ref, sup, quoted, prefix) do
    Process.group_leader(self(), Process.whereis(Output))
    result = ValCompiler.eval(quoted, prefix)
    send(runner, {:run_result, ref, result})
    Process.flag(:trap_exit, true)
    hold(runner, ref, sup)
  end

  defp hold(runner, ref, sup) do
    count = linked_count(sup)
    send(runner, {:run_status, ref, count})

    if count > 0 do
      receive do
        {:EXIT, ^sup, reason} ->
          shutdown_links(sup)
          exit(reason)

        {:EXIT, _pid, _reason} ->
          hold(runner, ref, sup)
      end
    end
  end

  defp shutdown_links(sup) do
    pids = linked_pids(sup)
    Enum.each(pids, &Process.exit(&1, :shutdown))

    deadline = System.monotonic_time(:millisecond) + 500

    Enum.each(pids, fn pid ->
      wait = max(deadline - System.monotonic_time(:millisecond), 0)

      receive do
        {:EXIT, ^pid, _reason} -> :ok
      after
        wait -> Process.exit(pid, :kill)
      end
    end)
  end

  defp kill_val_processes do
    output = Process.whereis(Output)

    victims =
      for pid <- Process.list(),
          pid != output,
          Process.info(pid, :group_leader) == {:group_leader, output},
          do: pid

    monitors =
      for pid <- victims do
        ref = Process.monitor(pid)
        Process.exit(pid, :kill)
        {ref, pid}
      end

    Enum.each(monitors, fn {ref, pid} ->
      receive do
        {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
      after
        1_000 -> Process.demonitor(ref, [:flush])
      end
    end)
  end

  defp linked_count(sup), do: length(linked_pids(sup))

  defp linked_pids(sup) do
    {:links, links} = Process.info(self(), :links)
    Enum.filter(links, &(is_pid(&1) and &1 != sup))
  end

  defp send_result({:ok, value}),
    do: Page.send(%{type: "result", value: inspect(value, pretty: true, limit: 50)})

  defp send_result({:compile_error, diagnostics}),
    do: Page.send(%{type: "compile_error", diagnostics: diagnostics})

  defp send_result({:exception, message, stacktrace}),
    do: Page.send(%{type: "exception", message: message, stacktrace: stacktrace})

  defp report(state, status, count) do
    Page.send(%{type: "status", status: status, processes: count})
    %{state | status: status, processes: count}
  end

  defp purge(prefix) do
    prefix_string = Atom.to_string(prefix) <> "."

    for {module, _} <- :code.all_loaded(),
        String.starts_with?(Atom.to_string(module), prefix_string) do
      :code.purge(module)
      :code.delete(module)
      :code.purge(module)
    end

    :ok
  end
end
