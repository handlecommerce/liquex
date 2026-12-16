# MIX_ENV=test mix run --no-start bench/performance.exs
# Time compilation separately with MIX_ENV=test mix compile --force --profile time.
defmodule Liquex.Bench do
  defmodule Entry do
    use Liquex.Drop, cacheable: false
    defstruct [:title]
    defliquid title(entry, _context), do: entry.title
  end

  def run do
    card = """
    <article class="card">
      {% if entry.visible and entry.title != blank %}
        <h2>{{ entry.title | escape }}</h2>
        <a href="/{{ entry.slug }}">{{ entry.label }}</a>
      {% endif %}
    </article>
    """

    entry = %{visible: true, title: "Oslo & Bergen", label: "Les mer", slug: "oslo"}
    context = Liquex.Context.new(%{entry: entry, entries: List.duplicate(entry, 50)})

    cases = [
      {"field", "{{ entry.title }}"},
      {"card", card},
      {"50 cards", String.duplicate(card, 50)},
      {"HTML + field",
       String.duplicate("<p>Blåbær &amp; {one brace}</p>\n", 500) <> "{{ entry.title }}"},
      {"indentation", String.duplicate(" ", 256) <> "text"},
      {"loop", "{% for entry in entries %}#{card}{% endfor %}"}
    ]

    for {name, template} <- cases do
      ast = Liquex.parse!(template)
      measure("parse " <> name, fn -> Liquex.parse!(template) end)
      measure("render " <> name, fn -> Liquex.render!(ast, context) end)
    end

    fields = Liquex.parse!(String.duplicate("{{ entry.title }}", 50))

    for {name, value} <- [
          {"map", entry},
          {"uncached Drop", %Entry{title: entry.title}},
          {"lazy field", %{title: fn -> entry.title end}}
        ] do
      ctx = Liquex.Context.new(%{entry: value})
      measure("render 50 reads / " <> name, fn -> Liquex.render!(fields, ctx) end)
    end

    template =
      String.duplicate("x", 96) <>
        "{% comment %}" <> String.duplicate("y", 100_000) <> "{% endcomment %}"

    [{:text, text} | _] = Liquex.parse!(template)

    IO.puts(
      "Text node retains #{:binary.referenced_byte_size(text)} bytes for #{byte_size(text)} bytes of text"
    )
  end

  def measure(name, fun) do
    fun.()
    {us, _} = :timer.tc(fn -> repeat(fun, 10) end)
    iterations = max(div(500_000, max(us, 1)), 1)

    samples =
      for _ <- 1..7 do
        {elapsed, _} = :timer.tc(fn -> repeat(fun, iterations) end)
        elapsed / iterations
      end

    median = Enum.at(Enum.sort(samples), 3)
    IO.puts("#{String.pad_trailing(name, 28)} #{Float.round(median, 3)} µs")
  end

  defp repeat(_fun, 0), do: :ok

  defp repeat(fun, n) do
    fun.()
    repeat(fun, n - 1)
  end
end

Liquex.Bench.run()
