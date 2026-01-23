defmodule Mangle.Instructions.Rotr do
  @moduledoc """
  Rotates the word buffer or string register right by a specified count or by 1
  if no count is specified.

  Characters shift right, with the rightmost character wrapping to the beginning.

  Syntax:
    load w, "world"
    rotr w, 2       # "world" => "ldwol"
    load s0, "hello"
    rotl s0         # "hello" => "ohell"
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State
  alias Mangle.Utils.Rotate

  @impl true
  def opcode, do: :rotr

  @impl true
  def execute(%State{} = state, [target, count_spec]) do
    {count, state} = State.resolve_value(state, count_spec)
    rotl(state, target, count)
  end

  def rotl(%State{chars: chars} = state, {:register, :string, :word}, count) do
    %State{state | chars: Rotate.rotate_list(chars, count, :right)}
  end

  def rotl(%State{} = state, {:register, :string, _index} = register, count) do
    {chars, state} = State.resolve_value(state, register)
    new_chars = Rotate.rotate_list(chars, count, :right)
    State.put_register(state, register, new_chars)
  end
end
