defmodule Beamtown.Runtime.OutputTest do
  use ExUnit.Case, async: false

  alias Beamtown.Runtime.{Output, TestBridge}

  setup do
    TestBridge.capture()
    :ok
  end

  test "IO.puts through Output becomes a stdout message" do
    IO.puts(Output, "hi ada")
    assert_receive {:page, %{type: "stdout", text: "hi ada\n"}}
  end

  test "IO.write and chardata work" do
    IO.write(Output, ["a", ?b, ["c"]])
    assert_receive {:page, %{type: "stdout", text: "abc"}}
  end

  test "converts latin1 and rejects invalid chars without crashing" do
    pid = Process.whereis(Output)
    :ok = :io.request(Output, {:put_chars, :latin1, <<233>>})
    assert_receive {:page, %{type: "stdout", text: "é"}}

    assert {:error, :badarg} = :io.request(Output, {:put_chars, :unicode, [1_114_112]})
    assert Process.whereis(Output) == pid
  end

  test "reading is not supported" do
    assert {:error, :enotsup} = IO.gets(Output, "> ")
  end

  test "processes using Output as group leader are captured" do
    pid =
      spawn(fn ->
        Process.group_leader(self(), Process.whereis(Output))
        IO.puts("from a val")
      end)

    ref = Process.monitor(pid)
    assert_receive {:DOWN, ^ref, :process, ^pid, :normal}
    assert_receive {:page, %{type: "stdout", text: "from a val\n"}}
  end
end
