defmodule Beamtown.Runtime.ValSupervisor do
  use DynamicSupervisor

  def child_spec(arg) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [arg]},
      type: :supervisor,
      restart: :temporary
    }
  end

  def start_link(arg), do: DynamicSupervisor.start_link(__MODULE__, arg)

  @impl true
  def init(_arg), do: DynamicSupervisor.init(strategy: :one_for_one)
end
