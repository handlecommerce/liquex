defmodule Liquex.Parser.Field do
  @moduledoc """
  Helper parsers for parsing fields
  """

  import NimbleParsec

  alias Liquex.Parser.Argument
  alias Liquex.Parser.Literal

  defcombinator(
    :identifier,
    ascii_char([?a..?z, ?A..?Z, ?_])
    |> repeat(ascii_char([?a..?z, ?A..?Z, ?0..?9, ?_, ?-]))
    |> optional(ascii_char([??]))
    |> reduce({List, :to_string, []})
  )

  @doc """
  Parses an identifier

  Identifiers can start with any letter or underscore.
    * The remaining characters may include digits
    * May end in a question mark (?)

  ## Examples

      * "my_variable"
      * "is_valid?"
      * "variable_1"
  """
  @spec identifier(NimbleParsec.t()) :: NimbleParsec.t()
  def identifier(combinator \\ empty())
  def identifier([]), do: parsec({__MODULE__, :identifier})

  # An extension may include a prefix in the identifier's reduction.
  def identifier(combinator), do: combinator |> concat(identifier()) |> reduce({Enum, :join, []})

  @doc """
  Parses a field

  ## Examples

      * "my_variable"
      * "my_variable.child_value"
      * "my_variable[0]"
      * "my_variable.child.value[3]"
  """
  @spec field(NimbleParsec.t()) :: NimbleParsec.t()
  def field(combinator \\ empty()) do
    key_access =
      ignore(string("."))
      |> concat(identifier())
      |> unwrap_and_tag(:key)

    accessor =
      ignore(string("["))
      |> ignore(Literal.whitespace())
      |> Argument.argument()
      |> ignore(Literal.whitespace())
      |> ignore(string("]"))
      |> unwrap_and_tag(:accessor)

    combinator
    |> identifier()
    |> unwrap_and_tag(:key)
    |> repeat(choice([accessor, key_access]))
    |> tag(:field)
  end
end
