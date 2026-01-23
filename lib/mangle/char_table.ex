defmodule Mangle.CharTable do
  @moduledoc """
  A character table for weighted random character selection.

  Character tables store a list of characters with associated weights.
  When selecting a character, the probability of each character being
  selected is proportional to its weight.

  ## Creating Tables

  From a string (equal weights):

      {:ok, table} = CharTable.from_string("aeiou")

  From a frequency map (custom weights):

      {:ok, table} = CharTable.from_frequencies(%{?a => 2.93, ?e => 4.54})

  ## Selecting Characters

  Selection uses a rand_state and returns the selected character along
  with the updated rand_state:

      {char, new_rand_state} = CharTable.select_random(table, rand_state)
  """

  alias __MODULE__

  @type grapheme :: char() | {char(), char()} | {char(), char(), char()}

  @type t :: %__MODULE__{
          chars: [grapheme()],
          weights: [float()],
          cumulative: [float()],
          char_set: MapSet.t(char())
        }

  defstruct chars: [], weights: [], cumulative: [], char_set: MapSet.new()

  def build(source) when is_binary(source), do: from_string(source)
  def build(source) when is_list(source), do: from_charlist(source)
  def build(source) when is_map(source), do: from_frequencies(source)
  def build(%CharTable{} = source), do: source

  @doc """
  Creates a character table from a string.

  Each character in the string gets equal weight (1.0).
  Returns `{:error, reason}` if the string is empty.
  """

  def from_charlist([]), do: {:error, "cannot create table from empty char list"}

  def from_charlist(chars) when is_list(chars) do
    weights = List.duplicate(1.0, length(chars))
    cumulative = build_cumulative(weights)
    char_set = build_char_set(chars)

    {:ok,
     %CharTable{
       chars: chars,
       weights: weights,
       cumulative: cumulative,
       char_set: char_set
     }}
  end

  def from_string(""), do: {:error, "cannot create table from empty string"}

  def from_string(str) when is_binary(str) do
    from_charlist(String.to_charlist(str))
  end

  @doc """
  Creates a character table from a frequency map.

  The map keys are character codepoints, values are weights (integer or float).
  Weights are normalized so they sum to 1.0.
  Characters with zero weight are excluded.
  Returns `{:error, reason}` if the map is empty or all weights are zero.
  """
  @spec from_frequencies(map()) :: {:ok, t()} | {:error, String.t()}
  def from_frequencies(freq) when freq == %{} do
    {:error, "cannot create table from empty frequency map"}
  end

  def from_frequencies(freq) when is_map(freq) do
    # Filter out zero weights and convert to list of {char, weight}
    entries =
      freq
      |> Enum.filter(fn {_char, weight} -> weight > 0 end)
      |> Enum.sort_by(fn {char, _weight} -> char end)

    case entries do
      [] ->
        {:error, "cannot create table with all zero weights"}

      entries ->
        chars = Enum.map(entries, fn {char, _} -> char end)
        raw_weights = Enum.map(entries, fn {_, weight} -> weight / 1 end)
        total = Enum.sum(raw_weights)
        weights = Enum.map(raw_weights, fn w -> w / total end)
        cumulative = build_cumulative(weights)
        char_set = build_char_set(chars)

        {:ok,
         %CharTable{
           chars: chars,
           weights: weights,
           cumulative: cumulative,
           char_set: char_set
         }}
    end
  end

  @doc """
  Attempts to match a given character against the char table. In the case where
  a 'char' is a digraph or trigraph it should match any position. i.e. {a, b}
  should match 'a' or 'b', and {a, b, c} should match 'a', 'b', or 'c'.

  Uses a pre-computed MapSet for O(1) lookup.
  """
  def match_char(%CharTable{char_set: char_set}, pot_char) when is_integer(pot_char) do
    MapSet.member?(char_set, pot_char)
  end

  @doc """
  Selects a random grapheme from the table using weighted probability.

  Returns `{grapheme, new_rand_state}` where the probability of selecting
  each grapheme is proportional to its weight. A grapheme may be a single
  character, a digraph tuple like `{?s, ?h}`, or a trigraph tuple like `{?k, ?t, ?h}`.
  """
  @spec select_random(t(), :rand.state()) :: {grapheme(), :rand.state()}
  def select_random(%CharTable{chars: chars, cumulative: cumulative}, rand_state) do
    {random, new_rand_state} = :rand.uniform_s(rand_state)

    index =
      Enum.find_index(cumulative, fn c -> random <= c end) ||
        length(chars) - 1

    {Enum.at(chars, index), new_rand_state}
  end

  @doc """
  Checks if a grapheme is a member of this table.

  Returns true if the grapheme is in the table's character set.
  A grapheme may be a single character, a digraph tuple like `{?s, ?h}`,
  or a trigraph tuple like `{?k, ?t, ?h}`.
  """
  @spec member?(t(), grapheme()) :: boolean()
  def member?(%CharTable{chars: chars}, grapheme) do
    grapheme in chars
  end

  @doc """
  Formats a character table for display.

  Returns a multi-line string showing each grapheme with its probability
  as a percentage. Single characters, digraphs, and trigraphs are all
  rendered as readable strings.

  ## Example

      iex> {:ok, table} = CharTable.from_frequencies(%{?a => 2.0, {?s, ?h} => 1.0})
      iex> CharTable.format(table)
      "  a: 66.67%\\n sh: 33.33%"
  """
  @spec format(t()) :: String.t()
  def format(%CharTable{chars: chars, weights: weights}, compact \\ false) do
    separator = if compact, do: ", ", else: "\n"

    Enum.zip(chars, weights)
    |> Enum.map(fn {grapheme, weight} ->
      grapheme_str =
        if compact,
          do: format_grapheme(grapheme),
          else: format_grapheme(grapheme) |> String.pad_leading(3)

      percentage = weight * 100.0

      perc_str =
        if compact,
          do: :erlang.float_to_binary(percentage, decimals: 1),
          else: :erlang.float_to_binary(percentage, decimals: 1) |> String.pad_leading(5)

      "#{grapheme_str}: #{perc_str}%"
    end)
    |> Enum.join(separator)
  end

  defp format_grapheme(char) when is_integer(char), do: <<char::utf8>>
  defp format_grapheme({c1, c2}), do: <<c1::utf8, c2::utf8>>
  defp format_grapheme({c1, c2, c3}), do: <<c1::utf8, c2::utf8, c3::utf8>>

  # Builds cumulative distribution from normalized weights
  defp build_cumulative(weights) do
    total = Enum.sum(weights)
    normalized = Enum.map(weights, fn w -> w / total end)

    normalized
    |> Enum.scan(0, &(&1 + &2))
    |> Enum.map(fn c -> min(c, 1.0) end)
  end

  # Builds a MapSet of all matchable single characters from the chars list.
  # Digraphs and trigraphs are expanded so all characters are included.
  defp build_char_set(chars) do
    chars
    |> Enum.flat_map(fn
      {char_1, char_2, char_3} -> [char_1, char_2, char_3]
      {char_1, char_2} -> [char_1, char_2]
      char -> [char]
    end)
    |> MapSet.new()
  end
end
