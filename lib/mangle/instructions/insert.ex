defmodule Mangle.Instructions.Insert do
  @moduledoc """
  Implements the `insert` instruction that inserts one or more characters into
  a string register at a specified index.

  # Syntax
      insert w, 0, 'a'        # insert 'a' at the beginning of the word
      insert w, c, 97         # insert 'a' at position c
      insert s0, i1, ta       # insert random grapheme from ta at position i1 in s0
      insert w, i1, s0        # insert contents of s0 into w at position i1

  When a digraph or trigraph is selected from a table register, all characters
  are inserted sequentially at consecutive positions.
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  alias Mangle.Utils.Case
  import Mangle.Guards

  @impl true
  def opcode, do: :insert

  @impl true
  def execute(%State{} = state, [target, index_spec, source]) when is_char_source(source) do
    {index, state} = State.resolve_value(state, index_spec)
    {char, state} = State.resolve_value(state, source)

    case char do
      {char1, char2, char3} ->
        state
        |> insert(target, index, char1)
        |> insert(target, index + 1, char2)
        |> insert(target, index + 2, char3)

      {char1, char2} ->
        state
        |> insert(target, index, char1)
        |> insert(target, index + 1, char2)

      char ->
        insert(state, target, index, char)
    end
  end

  def execute(%State{} = state, [target, index_spec, source]) when is_string_source(source) do
    {index, state} = State.resolve_value(state, index_spec)
    {str, state} = State.resolve_value(state, source)

    {state, _} =
      Enum.reduce_while(str, {state, index}, fn char, {state, c_index} ->
        new_state = insert(state, target, c_index, char)

        if new_state.error do
          {:halt, {new_state, c_index}}
        else
          {:cont, {new_state, c_index + 1}}
        end
      end)

    state
  end

  defp insert(
         %State{chars: chars} = state,
         {:register, :string, :word},
         index,
         char
       )
       when is_integer(index) and is_integer(char) do
    new_chars = List.insert_at(chars, index, Case.lowercase(char))
    %State{state | chars: new_chars}
  end

  defp insert(
         %State{} = state,
         {:register, :string, _index} = register,
         index,
         char
       ) do
    {chars, state} = State.get_register(state, register)
    new_chars = List.insert_at(chars, index, Case.lowercase(char))
    State.put_register(state, register, new_chars)
  end
end
