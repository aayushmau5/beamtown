defmodule Beamtown.Runtime.Output do
  use GenServer

  alias Beamtown.Runtime.Page

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @impl true
  def init(nil), do: {:ok, nil}

  @impl true
  def handle_info({:io_request, from, reply_as, request}, state) do
    Kernel.send(from, {:io_reply, reply_as, handle_request(request)})
    {:noreply, state}
  end

  def handle_info(_message, state), do: {:noreply, state}

  defp handle_request({:put_chars, encoding, chars}), do: put(fn -> chars end, encoding)

  defp handle_request({:put_chars, encoding, module, function, args}),
    do: put(fn -> apply(module, function, args) end, encoding)

  defp handle_request({:requests, requests}) do
    Enum.reduce_while(requests, :ok, fn request, :ok ->
      case handle_request(request) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp handle_request({:get_opts}), do: [binary: true, encoding: :unicode]
  defp handle_request({:setopts, _opts}), do: :ok
  defp handle_request({:get_geometry, _}), do: {:error, :enotsup}
  defp handle_request(_other), do: {:error, :enotsup}

  defp put(chars_fun, encoding) do
    case :unicode.characters_to_binary(chars_fun.(), encoding, :unicode) do
      text when is_binary(text) ->
        Page.send(%{type: "stdout", text: text})
        :ok

      _invalid ->
        {:error, :badarg}
    end
  rescue
    _error -> {:error, :badarg}
  end
end
