defmodule Beamtown.Runtime.Page do
  def send(message) when is_map(message), do: Popcorn.JS.send(message)
end
