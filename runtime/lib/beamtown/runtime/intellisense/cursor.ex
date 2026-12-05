defmodule Beamtown.Runtime.Intellisense.Cursor do
  def before(source, line, column) do
    lines = String.split(source, "\n")
    prior = Enum.take(lines, max(line - 1, 0))
    current = lines |> Enum.at(line - 1, "") |> take_utf16(max(column - 1, 0))
    Enum.join(prior ++ [current], "\n")
  end

  defp take_utf16(text, units) do
    case :unicode.characters_to_binary(text, :utf8, {:utf16, :little}) do
      utf16 when is_binary(utf16) ->
        utf16
        |> binary_part(0, min(units * 2, byte_size(utf16)))
        |> :unicode.characters_to_binary({:utf16, :little}, :utf8)
        |> complete_part()

      _invalid ->
        String.slice(text, 0, units)
    end
  end

  defp complete_part(text) when is_binary(text), do: text
  defp complete_part({_status, text, _rest}), do: text
end
