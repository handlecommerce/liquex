defmodule Liquex.Parser.TextTest do
  use ExUnit.Case, async: true

  import NimbleParsec

  alias Liquex.Parser.Base
  alias Liquex.Parser.Field
  alias Liquex.Parser.Literal
  alias Liquex.Tag.ObjectTag

  defparsec(:prefixed_text, string(">") |> Literal.text())
  defparsec(:prefixed_name, string("@") |> Field.identifier())

  test "text stays a single node through braces, Unicode and untrimmed whitespace" do
    text = "Blåbær 🌱 {color: red} {\r\n\t" <> String.duplicate(" ", 4096)

    assert {:ok,
            [
              {:text, ^text},
              {{:tag, ObjectTag}, [field: [key: "title"], filters: []]},
              {:text, "{"}
            ]} = Liquex.parse(text <> "{{ title }}{")
  end

  test "cached text does not retain a discarded comment or the template's parent binary" do
    text = String.duplicate("x", 96)
    template = text <> "{% comment %}" <> String.duplicate("y", 8192) <> "{% endcomment %}"
    slice = binary_part(template, 0, byte_size(text))

    for input <- [template, slice] do
      assert [{:text, fragment} | _] = Liquex.parse!(input)
      assert fragment == text
      assert :binary.referenced_byte_size(fragment) == byte_size(text)
    end
  end

  test "trim markers leave non-Liquid whitespace and preserve source positions" do
    prefix = "å{\n\u00A0"
    spaces = String.duplicate(" \t\r\n", 256)
    template = prefix <> spaces <> "{{- x -}}\n  {% broken %}"
    start = 11
    line_start = start + byte_size(prefix <> spaces <> "{{- x -}}\n")
    offset = line_start + 2

    assert {:error, _, "{% broken %}", %{a: 1}, {262, ^line_start}, ^offset} =
             Base.parse(template, byte_offset: start, line: {4, 7}, context: %{a: 1})

    assert [{:text, ^prefix}, {{:tag, ObjectTag}, _}] =
             Liquex.parse!(prefix <> spaces <> "{{- x }}")

    assert [{:text, ^prefix}, {{:tag, Liquex.Tag.BreakTag}, []}] =
             Liquex.parse!(prefix <> spaces <> "{%- break %}")
  end

  test "invalid and incomplete UTF-8 stop at the first invalid byte" do
    for rest <- [<<255>>, <<240, 159>>, <<192, 128>> <> "{{ x }}"] do
      assert {:error, _, ^rest, %{}, {2, 3}, 7} = Base.parse("ø\n🌱" <> rest)
    end
  end

  test "custom parsers can still pipe a combinator into text and identifiers" do
    assert {:ok, [text: ">a>b"], "!", _, _, _} = prefixed_text(">a>b!")
    assert {:ok, ["@entry-name?"], "!", _, _, _} = prefixed_name("@entry-name?!")
  end
end
