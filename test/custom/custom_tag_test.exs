defmodule Liquex.Custom.CustomTagTest do
  @moduledoc false
  use ExUnit.Case, async: true

  defmodule CustomTag do
    @moduledoc false

    @behaviour Liquex.Tag

    import NimbleParsec

    @impl true
    # Parse <<Custom Tag>>
    def parse() do
      text =
        lookahead_not(string(">>"))
        |> utf8_char([])
        |> times(min: 1)
        |> reduce({Kernel, :to_string, []})
        |> tag(:text)

      ignore(string("<<"))
      |> optional(text)
      |> ignore(string(">>"))
    end

    @impl true
    def render(contents, context) do
      {result, _context} = Liquex.Render.render!(contents, context)
      {["Custom Tag: ", result], context}
    end
  end

  defmodule CaptionTag do
    @behaviour Liquex.Tag
    import NimbleParsec
    alias Liquex.Parser.{Literal, Object, Tag}

    defcombinator(
      :options,
      ignore(string("{"))
      |> ignore(Literal.whitespace())
      |> repeat(lookahead_not(string("}")) |> Object.arguments())
      |> ignore(Literal.whitespace())
      |> ignore(string("}"))
    )

    @impl true
    def parse do
      ignore(Tag.open_tag())
      |> ignore(string("caption"))
      |> ignore(Literal.whitespace())
      |> parsec({__MODULE__, :options})
      |> ignore(Tag.close_tag())
    end

    @impl true
    def render([keyword: ["text", field]], context), do: Liquex.Argument.eval(field, context)
  end

  defmodule CustomParser do
    use Liquex.Parser, tags: [CustomTag, CaptionTag]
  end

  describe "custom tag" do
    test "a nested tag can parse keyword arguments through a remote combinator" do
      template = "{% if visible %}A  {%- caption { text: entry.title } -%}  B{% endif %}"
      ast = Liquex.parse!(template, CustomParser)
      {result, _} = Liquex.render!(ast, %{visible: true, entry: %{title: "Blåbær"}})
      assert IO.iodata_to_binary(result) == "ABlåbærB"
    end

    test "adds a custom tag" do
      {:ok, template} = Liquex.parse("<<Hello World!>>", CustomParser)

      assert [
               {{:tag, CustomTag}, [text: ["Hello World!"]]}
             ] == template

      assert elem(Liquex.render!(template), 0)
             |> to_string()
             |> String.trim() == "Custom Tag: Hello World!"
    end
  end
end
