defmodule Beamtown.Runtime.LogForwarderTest do
  use ExUnit.Case, async: false

  require Logger

  alias Beamtown.Runtime.TestBridge

  setup do
    TestBridge.capture()
    :ok
  end

  test "error logs reach the page" do
    Logger.error("something broke")
    assert_receive {:page, %{type: "log", level: "error", message: message}}
    assert message =~ "something broke"
  end

  test "module prefixes are hidden in forwarded logs" do
    Logger.error("Beamtown.Vals.A.B.Thing failed")
    assert_receive {:page, %{type: "log", message: message}}
    assert message =~ "Thing failed"
    refute message =~ "Beamtown.Vals"
  end

  test "info logs do not" do
    Logger.info("fine")
    refute_receive {:page, %{type: "log"}}, 100
  end
end
