defmodule Beamtown.Runtime.TestBridge do
  def capture(pid \\ self()), do: :persistent_term.put({__MODULE__, :sink}, pid)

  def await_ready(_opts), do: :ok

  def run_js(_code, _args, _opts), do: nil

  def send(message) do
    case :persistent_term.get({__MODULE__, :sink}, nil) do
      nil -> :ok
      pid -> Kernel.send(pid, {:page, message})
    end

    :ok
  end
end
