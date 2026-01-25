defmodule Mangle.Analyzer.Histogram do
  alias Mangle.Analyzer.Model

  @bin_count 20

  def histogram(model, words) do
    fitness_scores = Enum.map(words, fn word -> Model.fitness(model, word) end)

    min_score = Enum.min(fitness_scores)
    max_score = Enum.max(fitness_scores)
    bin_size = (max_score - min_score) / @bin_count

    {min_score, max_score, bin_size,
     Enum.reduce(fitness_scores, %{}, fn score, acc ->
       bin_index = Float.floor((score - min_score) / bin_size) |> trunc()
       # Ensure edge case (max_score) falls into last bin
       bin_index = if bin_index == @bin_count, do: @bin_count - 1, else: bin_index
       Map.update(acc, bin_index, 1, &(&1 + 1))
     end)}
  end

  def print_histogram({min_score, _max_score, bin_size, histogram}) do
    # 3️⃣ Print histogram
    IO.puts("Histogram of fitness scores:")

    for i <- 0..(@bin_count - 1) do
      range_start = min_score + i * bin_size
      range_end = range_start + bin_size
      count = Map.get(histogram, i, 0)

      IO.puts(
        "#{Float.round(range_start, 2)} - #{Float.round(range_end, 2)} | #{String.duplicate("*", div(count, 50))} (#{count})"
      )
    end
  end
end
