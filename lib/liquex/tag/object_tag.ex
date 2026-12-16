defmodule Liquex.Tag.ObjectTag do
  @moduledoc """
  Objects contain the content that Liquid displays on a page. Objects and
  variables are displayed when enclosed in double curly braces: {{ and }}.

  ### Input

      {{ page.title }}

  ### Output

      Introduction

  In this case, Liquid is rendering the content of the title property of the
  page object, which contains the text Introduction.
  """

  @behaviour Liquex.Tag
  import NimbleParsec

  alias Liquex.Context

  alias Liquex.Parser.Argument
  alias Liquex.Parser.Literal
  alias Liquex.Parser.Object

  alias Liquex.Render

  def parse do
    ignore(string("{{"))
    |> ignore(optional(string("-")))
    |> ignore(Literal.whitespace())
    |> Argument.argument()
    |> optional(filters())
    |> ignore(Literal.whitespace())
    |> ignore(choice([close_object_remove_whitespace(), string("}}")]))
  end

  @spec filters(NimbleParsec.t()) :: NimbleParsec.t()
  def filters(combinator \\ empty()) do
    combinator
    |> tag(repeat(filter()), :filters)
  end

  defdelegate filter(), to: Object
  defdelegate close_object_remove_whitespace(), to: Object

  def render([argument, filters: filters], %Context{} = context) do
    {value, context} = Liquex.Argument.eval(argument, context)
    {result, context} = Render.apply_filters(value, filters, context)

    {Render.to_output_string(result), context}
  end
end
