defmodule Beamtown.Runtime.Application do
  use Application

  @impl true
  def start(_type, _args) do
    Beamtown.Runtime.LogForwarder.attach()

    children = [
      Beamtown.Runtime.Output,
      {DynamicSupervisor, name: Beamtown.Runtime.Runs, strategy: :one_for_one},
      Beamtown.Runtime.Runner,
      Beamtown.Runtime.Intellisense
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: Beamtown.Runtime.Supervisor)
  end
end
