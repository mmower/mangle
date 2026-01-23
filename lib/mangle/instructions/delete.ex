defmodule Mangle.Instructions.Delete do
  @moduledoc """
  Implements the `delete` instruction to remove one or more characters from a
  string register.

  # Syntax
    delete s0, i0, i1     # delete i1 characters in s0 starting at offset i0

  # Operation
  Deletes one or more characters from a string register at a specified position.
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :delete

  @impl true
  def execute(%State{} = state, [register, index_spec, count_spec]) do
    {index, state} = State.resolve_value(state, index_spec)
    {count, state} = State.resolve_value(state, count_spec)
    {chars, state} = State.get_register(state, register)

    case delete_chars(chars, index, count) do
      {:ok, chars} ->
        State.put_register(state, register, chars)

      {:error, message} ->
        State.set_error(state, message)
    end
  end

  def delete_chars(chars, _index, _count) when length(chars) == 0 do
    {:error, "Cannot delete in empty string register"}
  end

  def delete_chars(chars, index, _count) when index < 0 or index > length(chars) - 1 do
    {:error, "Invalid index #{index} (must be in the range 0..#{length(chars) - 1})"}
  end

  def delete_chars(chars, index, 1) do
    {:ok, List.delete_at(chars, index)}
  end

  def delete_chars(chars, index, count) do
    {:ok, Enum.slice(chars, 0, index) ++ Enum.slice(chars, index + count, length(chars))}
  end
end
