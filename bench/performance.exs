# MIX_ENV=test mix run --no-start bench/performance.exs
# Time compilation separately with MIX_ENV=test mix compile --force --profile time.
defmodule Liquex.Bench do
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
