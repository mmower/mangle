defmodule Mangle.Analyzer.Model do
  @moduledoc """
  Represents a model that can be used for comparing the "likeness" of a given
  word to a stored model derived from a corpus of text.

  For example we can train against English words to create an "English" model
  and then use Model.likeness(model, "word") to compute the likeness of a given
  word.

  Build a model by passing in a word list to Model.build/1
    model =
      "english-words-27k.txt"
      |> File.read!()
      |> String.split("\\n", trim: true)
      |> Model.build()

  Build a trigram model:
    model = Model.build(words, ngram: 3)

  Build without length penalty:
    model = Model.build(words, length_penalty: false)

  Build with run penalty (penalizes consecutive high-surprisal n-grams):
    model = Model.build(words, run_penalty: true)

  Now you can use the model to get base fitness:
      Model.fitness(model, word)

  Or a likeness score computed 0.0-1.0
      Model.likeness(model, word)

  A model can be saved
      Model.save!(model, file_path)

  A model can be loaded
      Model.load!(file_path)
  """
  defstruct ngram_freqs: %{},
            context_freqs: %{},
            alphabet_size: 0,
            ngram_size: 2,
            length_penalty: true,
            run_penalty: false,
            run_penalty_threshold: 5.5,
            threshold: 0.0,
            slope: 0.0

  @doc """
  Save a compiled model to a file.
  """
  def save!(%__MODULE__{} = model, file_path) do
    File.write!(file_path, :erlang.term_to_binary(model))
  end

  @doc """
  Read a compiled model from a file.
  """
  def load!(file_path) do
    File.read!(file_path) |> :erlang.binary_to_term()
  end

  @doc """
  Build a %Model{} from a file containing a list of words.
  """
  def build_from_file!(file_path, opts \\ []) do
    file_path
    |> File.read!()
    |> String.split("\n", trim: true)
    |> build(opts)
  end

  @doc """
  Build a %Model{} from a list of words.

  Options:
    - ngram: size of n-grams (default: 2 for bigrams, use 3 for trigrams, etc.)
    - length_penalty: whether to penalize words far from optimal length (default: true)
    - run_penalty: whether to penalize consecutive high-surprisal n-grams (default: false)
    - run_penalty_threshold: surprisal threshold for "high" (default: 5.5)
  """
  def build(word_list, opts \\ []) do
    ngram_size = Keyword.get(opts, :ngram, 2)
    length_penalty = Keyword.get(opts, :length_penalty, true)
    run_penalty = Keyword.get(opts, :run_penalty, false)
    run_penalty_threshold = Keyword.get(opts, :run_penalty_threshold, 5.5)

    ngram_freqs = ngram_frequencies(word_list, ngram_size)
    context_freqs = context_frequencies(ngram_freqs, ngram_size)
    alphabet_size = alphabet_size(word_list)

    model = %__MODULE__{
      ngram_freqs: ngram_freqs,
      context_freqs: context_freqs,
      alphabet_size: alphabet_size,
      ngram_size: ngram_size,
      length_penalty: length_penalty,
      run_penalty: run_penalty,
      run_penalty_threshold: run_penalty_threshold
    }

    threshold = percentile_threshold(model, word_list)
    slope = compute_slope(model, word_list)

    %__MODULE__{model | threshold: threshold, slope: slope}
  end

  @doc """
  Return the likeness (0.0-1.0) for a word based on the model.
  """
  def likeness(model, word) do
    f = fitness(model, word)
    1 / (1 + :math.exp(model.slope * (f - model.threshold)))
  end

  @doc """
  Return the fitness score for a word based on the model.
  """
  def fitness(model, word) do
    surprisal_per_ngram = surprisal(model, word)
    ngram_count = max(length(surprisal_per_ngram), 1)
    surprisal_score = Enum.sum(surprisal_per_ngram) / ngram_count

    # Apply length penalty if enabled
    score_with_length =
      if model.length_penalty do
        word_len = String.length(word)
        surprisal_score + length_prior(word_len)
      else
        surprisal_score
      end

    # Apply run penalty if enabled
    if model.run_penalty do
      run_pen = compute_run_penalty(surprisal_per_ngram, model.run_penalty_threshold)
      score_with_length + run_pen
    else
      score_with_length
    end
  end

  def percentile_threshold(model, word_list, percentile \\ 0.9) do
    scores = Enum.map(word_list, fn word -> fitness(model, word) end) |> Enum.sort()
    idx = Float.floor(length(scores) * percentile) |> trunc()
    Enum.at(scores, min(idx, length(scores) - 1))
  end

  def compute_threshold(model, word_list) do
    fitness_values = Enum.map(word_list, &fitness(model, &1))
    Enum.sum(fitness_values) / max(length(fitness_values), 1)
  end

  def compute_slope(model, word_list, low_percentile \\ 0.05, high_percentile \\ 0.95) do
    scores = Enum.map(word_list, fn word -> fitness(model, word) end) |> Enum.sort()
    len = length(scores)
    f_low = Enum.at(scores, max(0, trunc(len * low_percentile)))
    f_high = Enum.at(scores, min(len - 1, trunc(len * high_percentile)))
    range = f_high - f_low

    if range == 0 do
      1.0
    else
      2.944 / range
    end
  end

  # Length penalty: quadratic penalty for words far from optimal length
  @length_penalty_exp 2
  @sigma 2.5
  @mu 6.0

  defp length_prior(len) do
    :math.pow((len - @mu) / @sigma, @length_penalty_exp)
  end

  @doc """
  Compute the run penalty for a list of surprisal values.

  Consecutive high-surprisal n-grams (above threshold) are penalized exponentially:
  - Run of 1: no penalty
  - Run of 2: +1
  - Run of 3: +3
  - Run of 4: +7
  - Run of n: 2^(n-1) - 1
  """
  def compute_run_penalty(surprisals, threshold) do
    penalties =
      surprisals
      |> Enum.map(&(&1 > threshold))
      |> find_runs()
      |> Enum.filter(fn {high, _len} -> high end)
      |> Enum.map(fn {_high, len} -> run_length_penalty(len) end)

    if Enum.empty?(penalties), do: 0.0, else: Enum.sum(penalties)
  end

  # Exponential penalty for run length
  defp run_length_penalty(len) when len <= 1, do: 0.0
  defp run_length_penalty(len), do: :math.pow(2, len - 1) - 1

  @doc """
  Find runs of consecutive identical values in a list.

  Returns a list of {value, length} tuples.

  ## Examples

      iex> Model.find_runs([true, true, false, true])
      [{true, 2}, {false, 1}, {true, 1}]
  """
  def find_runs([]), do: []

  def find_runs([first | rest]) do
    {runs, current, count} =
      Enum.reduce(rest, {[], first, 1}, fn val, {runs, current, count} ->
        if val == current do
          {runs, current, count + 1}
        else
          {[{current, count} | runs], val, 1}
        end
      end)

    Enum.reverse([{current, count} | runs])
  end

  def surprisal(model, word) do
    word
    |> word_to_ngrams(model.ngram_size)
    |> Enum.map(fn ngram ->
      -:math.log2(p_curr_given_context(model, ngram))
    end)
  end

  @doc """
  Compute n-gram frequencies from a word list.
  """
  def ngram_frequencies(word_list, ngram_size) when is_list(word_list) do
    Enum.reduce(word_list, %{}, fn word, freqs ->
      word
      |> word_to_ngrams(ngram_size)
      |> Enum.reduce(freqs, fn ngram, acc ->
        Map.update(acc, ngram, 1, &(&1 + 1))
      end)
    end)
  end

  @doc """
  Compute context frequencies (n-1 gram frequencies) from n-gram frequencies.
  """
  def context_frequencies(ngram_freqs, ngram_size) do
    Enum.reduce(ngram_freqs, %{}, fn {ngram, count}, context_freqs ->
      # Context is all but the last element of the n-gram
      context = ngram |> Tuple.to_list() |> Enum.take(ngram_size - 1) |> List.to_tuple()
      Map.update(context_freqs, context, count, &(&1 + count))
    end)
  end

  def alphabet_size(word_list) do
    size =
      word_list
      |> Enum.flat_map(&(String.downcase(&1) |> String.to_charlist()))
      |> MapSet.new()
      |> MapSet.size()

    # +2 because of ^ and $
    size + 2
  end

  @doc """
  Compute P(current | context) with add-one smoothing.
  """
  def p_curr_given_context(
        %__MODULE__{
          ngram_freqs: ngram_freqs,
          context_freqs: context_freqs,
          alphabet_size: alphabet_size
        },
        ngram
      ) do
    ngram_count = Map.get(ngram_freqs, ngram, 0)
    context = ngram |> Tuple.to_list() |> Enum.drop(-1) |> List.to_tuple()
    context_count = Map.get(context_freqs, context, 0)
    (ngram_count + 1) / (context_count + alphabet_size)
  end

  @doc """
  Convert a word to a list of n-gram tuples.
  """
  def word_to_ngrams(word, ngram_size \\ 2) do
    word
    |> graphemes()
    |> ngrams(ngram_size)
  end

  def graphemes(word) do
    [?^] ++ string_to_chars(word) ++ [?$]
  end

  def ngrams(char_list, n) when is_list(char_list) do
    char_list
    |> Enum.chunk_every(n, 1, :discard)
    |> Enum.map(&List.to_tuple/1)
  end

  def string_to_chars(word) when is_binary(word) do
    word |> String.downcase() |> String.to_charlist()
  end

  # Legacy compatibility - keep old function names working
  def word_to_bigrams(word), do: word_to_ngrams(word, 2)
  def bigrams(char_list), do: ngrams(char_list, 2)
end
