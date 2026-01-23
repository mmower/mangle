defmodule Mangle.Instructions.Copy do
  @moduledoc """
  Implements the `copy` instruction to copy one or more characters from a given
  index of a string register to another string register.

  # Syntax
    copy w, 0, 2, s0    # copy the first two characters of w to s0

  # Operation
  Copies characters from a string register into another string register,
  implicitly this is a substring operation that overwrites the target
  register.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State
  @impl true
  def opcode, do: :copy

  @impl true
  def execute(%State{} = state, [source, index, count, target]) do
    {index, state} = State.resolve_value(state, index)
    {count, state} = State.resolve_value(state, count)
    copy(state, source, index, count, target)
  end

  def copy(state, source, index, count, target) do
    {src_chars, state} = State.get_register(state, source)
    chars = index..(index + count - 1) |> Enum.map(&Enum.at(src_chars, &1))
    State.put_register(state, target, chars)
  end
end
