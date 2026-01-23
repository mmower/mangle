defmodule Mangle.Instructions.Dup do
  @moduledoc """
  Implements the `dup` instruction to duplicates a character at a position in a
  string register.

  # Syntax
    dup w, 0, 1         # "mad" => "mmad"
    dup s0, 1, 2        # "bad" => "baaad"

  # Operation
  The character at the specified index is duplicated `count` times, inserting
  the copies immediately after the original character.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :dup

  @impl true
  def execute(%State{} = state, [target, index_spec, count_spec]) do
    {index, state} = State.resolve_value(state, index_spec)
    {count, state} = State.resolve_value(state, count_spec)
    {chars, state} = State.get_register(state, target)

    case dup(chars, index, count) do
      {:ok, chars} ->
        State.put_register(state, target, chars)

      {:error, message} ->
        State.set_error(state, message)
    end
  end

  def dup(chars, index, _count) when index < 0 or index > length(chars) - 1 do
    {:error, "Invalid index (must be in the range 0..#{length(chars) - 1})"}
  end

  def dup(chars, index, count) do
    len = length(chars)
    char = Enum.at(chars, index)
    before_section = Enum.slice(chars, 0..index)

    after_section =
      if index < len - 1, do: Enum.slice(chars, index + 1, len - index), else: []

    duplication_section = List.duplicate(char, count)
    {:ok, before_section ++ duplication_section ++ after_section}
  end
end
