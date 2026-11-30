defmodule Beamtown.Runtime.RunnerTest do
  use ExUnit.Case, async: false

  alias Beamtown.Runtime.TestBridge

  setup do
    TestBridge.capture()
    GenServer.call(:runner, ["stop"])
    flush()
    :ok
  end

  defp run(source, key \\ "runner/test"), do: GenServer.call(:runner, ["run", key, source])

  defp flush do
    receive do
      {:page, _} -> flush()
    after
      0 -> :ok
    end
  end

  test "runs a script, streams output, then sends the result and idle status" do
    assert "ok" = run(~s|IO.puts("hi")\n1 + 1|)
    assert_receive {:page, %{type: "stdout", text: "hi\n"}}
    assert_receive {:page, %{type: "result", value: "2"}}
    assert_receive {:page, %{type: "status", status: "idle", processes: 0}}
  end

  test "reports compile errors without starting a run" do
    assert "ok" = run("defmodule :bad do\nend")
    assert_receive {:page, %{type: "compile_error", diagnostics: [%{line: 1}]}}
    assert_receive {:page, %{type: "status", status: "idle"}}
  end

  test "reports exceptions" do
    run(~s|raise "boom"|)
    assert_receive {:page, %{type: "exception", message: message}}
    assert message =~ "boom"
  end

  test "keeps linked processes running and counts them" do
    source = """
    defmodule Counter do
      use Agent
      def start_link(_), do: Agent.start_link(fn -> 0 end, name: :counter)
    end

    {:ok, _} = Counter.start_link([])
    :started
    """

    run(source)
    assert_receive {:page, %{type: "result", value: ":started"}}
    assert_receive {:page, %{type: "status", status: "running", processes: 1}}
    assert Process.whereis(:counter)
    assert %{"status" => "running", "processes" => 1} = GenServer.call(:runner, ["status"])
  end

  test "stop kills long-running processes and goes idle" do
    run("{:ok, _} = Agent.start_link(fn -> 0 end, name: :stoppable)\n:ok")
    assert_receive {:page, %{type: "status", status: "running", processes: 1}}
    pid = Process.whereis(:stoppable)
    ref = Process.monitor(pid)

    assert "ok" = GenServer.call(:runner, ["stop"])
    assert_receive {:DOWN, ^ref, :process, ^pid, _reason}
    assert_receive {:page, %{type: "status", status: "idle", processes: 0}}
  end

  test "a clean re-run replaces processes and modules" do
    run(
      "defmodule V do\n def n, do: 1\nend\n{:ok, _} = Agent.start_link(fn -> 0 end, name: :rerun)\nV.n()"
    )

    assert_receive {:page, %{type: "result", value: "1"}}
    first = Process.whereis(:rerun)

    run(
      "defmodule V do\n def n, do: 2\nend\n{:ok, _} = Agent.start_link(fn -> 0 end, name: :rerun)\nV.n()"
    )

    assert_receive {:page, %{type: "result", value: "2"}}
    refute first == Process.whereis(:rerun)
  end

  test "a busy loop does not block stop" do
    run("defmodule Spin do\n def go, do: go()\nend\nSpin.go()")
    Process.sleep(50)
    assert "ok" = GenServer.call(:runner, ["stop"], 2_000)
    assert_receive {:page, %{type: "status", status: "idle"}}
  end

  test "the process count drops when a linked process exits" do
    run(
      "{:ok, pid} = Agent.start_link(fn -> 0 end)\nspawn(fn -> Process.sleep(50); Agent.stop(pid) end)\n:ok"
    )

    assert_receive {:page, %{type: "status", status: "running", processes: 1}}
    assert_receive {:page, %{type: "status", status: "idle", processes: 0}}, 1_000
  end

  test "reports a crash from a linked process during the script" do
    run("{:ok, _} = Agent.start_link(fn -> raise \"init boom\" end)\n:ok")
    assert_receive {:page, %{type: "exception", message: message}}
    assert message =~ "init boom"
    assert_receive {:page, %{type: "status", status: "idle"}}
  end

  test "stop kills unlinked processes and a re-run can reuse their names" do
    source = """
    defmodule Srv do
      use GenServer
      def init(n), do: {:ok, n}
    end

    {:ok, _} = GenServer.start(Srv, 0, name: :orphan)
    :ok
    """

    run(source)
    assert_receive {:page, %{type: "result", value: ":ok"}}
    pid = Process.whereis(:orphan)
    ref = Process.monitor(pid)

    assert "ok" = GenServer.call(:runner, ["stop"])
    assert_receive {:DOWN, ^ref, :process, ^pid, _reason}

    run(source)
    assert_receive {:page, %{type: "result", value: ":ok"}}
  end
end
