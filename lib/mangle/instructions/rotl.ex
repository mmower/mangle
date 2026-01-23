defmodule Mangle.Instructions.Rotl do
  @moduledoc """
  Rotates the word buffer or string register left by a specified count or by 1
  if no count is specified.

  Characters shift left, with the leftmost characters wrapping to the end.

  Syntax:
    load w, "world"
    rotl w, 2       # "world" => "rldwo"
    load s0, "hello"
    rotl s0         # "hello" => "elloh"
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State
  alias Mangle.Utils.Rotate

  @impl true
  def opcode, do: :rotl

  @impl true
  def execute(%State{} = state, [target, count_spec]) do
    {count, state} = State.resolve_value(state, count_spec)
    rotl(state, target, count)
  end

  def rotl(%State{chars: chars} = state, {:register, :string, :word}, count) do
    %State{state | chars: Rotate.rotate_list(chars, count, :left)}
  end

  def rotl(%State{} = state, {:register, :string, _index} = register, count) do
    {chars, state} = State.resolve_value(state, register)
    new_chars = Rotate.rotate_list(chars, count, :left)
    State.put_register(state, register, new_chars)
  end
end
