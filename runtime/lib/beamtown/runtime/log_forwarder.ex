defmodule Beamtown.Runtime.LogForwarder do
  alias Beamtown.Runtime.Page

  @levels [:error, :critical, :alert, :emergency]

  def attach do
    :logger.add_handler(:beamtown_page, __MODULE__, %{level: :error})
  end

  def log(%{level: level} = event, _config) when level in @levels do
    message =
      event
      |> :logger_formatter.format(%{single_line: false, template: [:msg]})
      |> IO.chardata_to_string()
      |> Beamtown.Runtime.ValCompiler.unprefix()

    Page.send(%{type: "log", level: Atom.to_string(level), message: message})
  end

  def log(_event, _config), do: :ok
end
