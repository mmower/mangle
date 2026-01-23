defmodule Mangle.Instructions.Swap do
  @moduledoc """
  Swaps two characters in a string register.

  When operating on the word buffer (w), the case mask stays positional.
  Characters move through the case positions, adopting the case of their
  new position.

  ## Options

  - `:target` - Target to swap in: :w (word buffer) or :s0-:s9 (string register)
  - `:pos1` - First position (integer or register)
  - `:pos2` - Second position (integer or register)

  ## Examples

      swap w, 0, w.li        # swap first and last characters of w
      swap s0, i0, i1        # swap characters at i0 and i1 in s0
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :swap

  @impl true
  def execute(%State{} = state, [target, pos1_spec, pos2_spec]) do
    {chars, state} = State.get_register(state, target)
    {pos1, state} = State.resolve_value(state, pos1_spec)
    {pos2, state} = State.resolve_value(state, pos2_spec)

    cond do
      pos1 < 0 || pos1 >= length(chars) ->
        State.set_error(state, "Invalid swap index-1 #{pos1}")

      pos2 < 0 || pos2 >= length(chars) ->
        State.set_error(state, "Invalid swap index-2 #{pos2}")

      pos1 == pos2 ->
        state

      true ->
        State.put_register(state, target, swap(chars, pos1, pos2))
    end
  end

  def swap(chars, pos1, pos2) do
    char1 = Enum.at(chars, pos1)
    char2 = Enum.at(chars, pos2)

    chars
    |> List.replace_at(pos1, char2)
    |> List.replace_at(pos2, char1)
  end

  def swap(%State{chars: chars} = state, {:register, :string, :word}, pos1, pos2) do
    len = length(chars)

    cond do
      pos1 == pos2 ->
        state

      pos1 < 0 or pos1 >= len or pos2 < 0 or pos2 >= len ->
        state

      true ->
        char1 = Enum.at(chars, pos1)
        char2 = Enum.at(chars, pos2)

        new_chars =
          chars
          |> List.replace_at(pos1, char2)
          |> List.replace_at(pos2, char1)

        %State{state | chars: new_chars}
    end
  end

  def swap(%State{} = state, {:register, :string, _index} = register, pos1, pos2) do
    {chars, state} = State.get_register(state, register)
    len = length(chars)

    cond do
      pos1 == pos2 ->
        state

      pos1 < 0 or pos1 >= len or pos2 < 0 or pos2 >= len ->
        state

      true ->
        char1 = Enum.at(chars, pos1)
        char2 = Enum.at(chars, pos2)

        new_chars =
          chars
          |> List.replace_at(pos1, char2)
          |> List.replace_at(pos2, char1)

        State.put_register(state, register, new_chars)
    end
  end
end
