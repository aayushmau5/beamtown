defmodule Beamtown.Runtime.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Beamtown.Runtime.Output
    ]

    opts = [strategy: :one_for_one, name: Beamtown.Runtime.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
