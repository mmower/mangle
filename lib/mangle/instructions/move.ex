defmodule Mangle.Instructions.Move do
  @moduledoc """
  Implements the `move` instruction to move a character from one position of a
  string register to another position in the same register.

  # Syntax
    move w, 0, w.li     # move the first character to the end
    move s0, 1, 0       # swap the first and second characters

  # Operation
  The character is removed from the first index and inserted at the second
  index.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :move

  @impl true
  def execute(%State{} = state, [target, src_index_spec, dst_index_spec]) do
    {src_index, state} = State.resolve_value(state, src_index_spec)
    {dst_index, state} = State.resolve_value(state, dst_index_spec)
    move(state, target, src_index, dst_index)
  end

  def move(%State{chars: chars} = state, {:register, :string, :word}, src_index, dst_index) do
    %State{state | chars: list_move_char(chars, src_index, dst_index)}
  end

  def move(%State{} = state, {:register, :string, _index} = register, src_index, dst_index) do
    {chars, state} = State.get_register(state, register)
    new_chars = list_move_char(chars, src_index, dst_index)
    State.put_register(state, register, new_chars)
  end

  defp list_move_char(char_list, from, to) when is_list(char_list) and to < from do
    char = Enum.at(char_list, from)
    char_list |> List.delete_at(from) |> List.insert_at(to, char)
  end

  defp list_move_char(char_list, from, to) when is_list(char_list) and to > from do
    char = Enum.at(char_list, from)
    char_list |> List.delete_at(from) |> List.insert_at(to, char)
  end

  defp list_move_char(char_list, _, _), do: char_list
end
