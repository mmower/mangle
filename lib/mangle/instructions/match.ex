defmodule Mangle.Instructions.Match do
  @moduledoc """
  Implements the `match` instruction to compare characters in a string register
  with one or more comparison operands.

  # Syntax
    # match an 'a' at index `c` of the word register
    match w, 0, 'a'

    # match character in `i0` at index 1 of the `s0` string register
    match s0, 1, i0

    # match a character from `tv` at index `c` of the word register
    match w, c, tv

    # match a character from `tc`, followed by a character from `tv` and then another from `tc` starting at index c, of the word register
    match w, c, tc, tv, tc

    # match any character in s0 at index c followed by an 'x'
    match s0, c, ?, 'x'

    # match characters that satisfy the FSM in `m0` putting the matched length in `i0`
    match w, c, m0, i0

  # Operation
  Matches characters in a string register at a given index. If characters
  match the match operands the vm_flag is set to true, otherwise false.

  Where multiple match operands are specified match each at the next index.
  Matches can be either literal characters, character values in a register,
  wildcards (`?`), or characters from a table register.

  When matching against a table register the match succeeds if the next
  character in the source register matches any of the characters in the
  table.

  When matching against an FSM matcher the match succeeds if successive
  characters satisfy the FSM and the length of the match is placed in the
  specified index register.
  """
  @behaviour Mangle.Instruction

  alias Mangle.FSMMatcher
  alias Mangle.VM.State
  alias Mangle.CharTable

  import Mangle.Describe
  import Mangle.Guards

  @impl true
  def opcode, do: :match

  @impl true
  def execute(%State{} = state, [source, index, [{:string, pattern}]]) do
    execute(state, [source, index, pattern])
  end

  def execute(%State{} = state, [source, index, [{:register, :string, index} = register]]) do
    {chars, state} = State.get_register(state, register)
    execute(state, [source, index, chars])
  end

  def execute(%State{} = state, [source, index, match_register, size_register])
      when is_match_register(match_register) and is_index_register(size_register) do
    {chars, state} = State.get_register(state, source)
    {position, state} = resolve_index(state, index)
    {matcher, state} = State.get_register(state, match_register)

    {matched, size} =
      chars
      |> Enum.drop(position)
      |> Enum.reduce_while({matcher, 0}, &match_with_matcher/2)

    matched =
      case matched do
        %FSMMatcher.FSM{accept?: accept} -> accept
        value when is_boolean(value) -> value
      end

    state
    |> State.set_vm_flag(matched)
    |> State.put_register(size_register, size)
  end

  def execute(%State{} = state, [source, index, patterns]) do
    {chars, state} = State.get_register(state, source)
    {position, state} = resolve_index(state, index)

    {_position, state} =
      patterns
      |> Enum.reduce_while({position, state}, fn pattern, {position, state} ->
        case match_pattern(pattern, Enum.at(chars, position), state) do
          {true, state} ->
            {:cont, {position + 1, State.set_vm_flag(state, true)}}

          {false, state} ->
            {:halt, {position, State.set_vm_flag(state, false)}}
        end
      end)

    state
  end

  defp resolve_index(state, {:integer, index}) do
    {index, state}
  end

  defp resolve_index(state, register) when is_index_register(register) do
    State.get_register(state, register)
  end

  # nil in the char position means there was no character available to match
  defp match_pattern(_pattern, nil, state) do
    {false, state}
  end

  defp match_pattern(literal_char, char, state) when is_integer(literal_char) do
    {literal_char == char, state}
  end

  # match a character such as ?a
  defp match_pattern({type, pattern_char}, char, state)
       when type in [:char, :integer] and is_integer(pattern_char) do
    {pattern_char == char, state}
  end

  # The wildcard always matches (and there is always a character for it to match by this point)
  defp match_pattern(:wildcard, _char, state) do
    {true, state}
  end

  # match a character value in i0
  defp match_pattern(register, char, state) when is_index_register(register) do
    {match_char, state} = State.get_register(state, register)
    {char == match_char, state}
  end

  # match a character from a char table
  defp match_pattern({:register, :table, index} = register, char, state) do
    case State.get_char_table(state, index) do
      {:ok, char_table} ->
        if CharTable.match_char(char_table, char) do
          {true, state}
        else
          {false, state}
        end

      :error ->
        {false, State.set_error(state, "Illegal table access on #{register_name(register)}")}
    end
  end

  defp match_with_matcher(char, {matcher, size}) do
    case FSMMatcher.step(matcher, char) do
      :dead ->
        {:halt, {false, 0}}

      {:ok, matcher} ->
        if FSMMatcher.accept?(matcher) do
          {:halt, {true, size + 1}}
        else
          {:cont, {matcher, size + 1}}
        end
    end
  end
end
