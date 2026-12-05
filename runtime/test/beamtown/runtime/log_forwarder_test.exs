defmodule Beamtown.Runtime.LogForwarderTest do
  use ExUnit.Case, async: false

  require Logger

  alias Beamtown.Runtime.TestBridge

  setup do
    TestBridge.capture()
    :ok
  end

  defp log_from(group_leader, message) do
    parent = self()

    spawn_link(fn ->
      Process.group_leader(self(), group_leader)
      Logger.error(message)
      send(parent, :logged)
    end)

    assert_receive :logged
  end

  test "error logs reach the page" do
    log_from(Process.whereis(Beamtown.Runtime.Output), "something broke")
    assert_receive {:page, %{type: "log", level: "error", message: message}}
    assert message =~ "something broke"
  end

  test "module prefixes are hidden in forwarded logs" do
    log_from(Process.whereis(Beamtown.Runtime.Output), "Beamtown.Vals.A.B.Thing failed")
    assert_receive {:page, %{type: "log", message: message}}
    assert message =~ "Thing failed"
    refute message =~ "Beamtown.Vals"
  end

  test "error logs from another group leader do not reach the page" do
    {:ok, device} = StringIO.open("")
    log_from(device, "check noise")
    refute_receive {:page, %{type: "log"}}, 100
  end

  test "info logs do not" do
    Logger.info("fine")
    refute_receive {:page, %{type: "log"}}, 100
  end
end
