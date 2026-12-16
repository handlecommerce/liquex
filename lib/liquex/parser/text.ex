defmodule Liquex.Parser.Text do
  @moduledoc false

  # NimbleParsec's remote parsec/2 entry point. Keep the byte and line positions
  # in sync for enclosing block parsers and diagnostics. A traverse callback
  # can replace the remaining input but cannot advance those positions.
  def text__0(input, acc, _stack, context, line, offset) do
    case prefix_size(input) do
      0 ->
        {:error, "expected text", input, context, line, offset}

      size ->
        {text, rest} = :erlang.split_binary(input, size)
        # A cached node can outlive the input, including discarded comments
        # or a much larger binary that the template was sliced from.
        text = if :binary.referenced_byte_size(text) > size, do: :binary.copy(text), else: text
        line = advance_line(text, line, offset)
        {:ok, [{:text, text} | acc], rest, context, line, offset + size}
    end
  end

  # Look for a single brace first. The two-pattern search needs a compiled
  # search table, which costs more than scanning a short piece of markup.
  defp prefix_size(""), do: 0
  defp prefix_size(<<?{, marker, _::binary>>) when marker in [?{, ?%], do: 0

  defp prefix_size(input) do
    size =
      case :binary.match(input, "{") do
        :nomatch -> byte_size(input)
        {n, 1} -> before_brace(input, n)
      end

    # As with utf8_char/1, stop before malformed input so the enclosing
    # parser reports the position of the first invalid byte.
    case :unicode.characters_to_binary(binary_part(input, 0, size)) do
      text when is_binary(text) -> size
      {_, valid, _} -> byte_size(valid)
    end
  end

  defp before_brace(input, n) do
    case binary_part(input, n, byte_size(input) - n) do
      <<?{, marker, ?-, _::binary>> when marker in [?{, ?%] ->
        trim(input, n)

      <<?{, marker, _::binary>> when marker in [?{, ?%] ->
        n

      _ ->
        case :binary.match(input, ["{{", "{%"]) do
          :nomatch -> byte_size(input)
          {next, 2} -> before_brace(input, next)
        end
    end
  end

  defp trim(_, 0), do: 0

  defp trim(input, n) do
    if :binary.at(input, n - 1) in [?\s, ?\r, ?\n, ?\t], do: trim(input, n - 1), else: n
  end

  defp advance_line(text, {number, _} = line, offset) do
    case :binary.matches(text, "\n") do
      [] ->
        line

      breaks ->
        {last, 1} = List.last(breaks)
        {number + length(breaks), offset + last + 1}
    end
  end
end
