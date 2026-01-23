defmodule Mangle.Instructions.Reverse do
  @moduledoc """
  Reverses characters in the word buffer or a string register.

  Can reverse the entire string or just a portion specified by start and length.

  ## Examples
      reverse w               # reverses all characters in w: "hello" => "olleh"
      reverse s0, 0, i1       # reverses the first i1 characters in s0
      reverse w, 0, 3         # "hello" => "lehlo" (reverse first 3)
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State
  import Mangle.ProgHelper

  @impl true
  def opcode, do: :reverse

  @impl true
  def execute(%State{} = state, [target]) do
    execute(state, [target, i_value(0), len_prop(target)])
  end

  def execute(%State{} = state, [target, index_spec, len_spec]) do
    {index, state} = State.resolve_value(state, index_spec)
    {length, state} = State.resolve_value(state, len_spec)
    {chars, state} = State.get_register(state, target)
    chars = reverse(chars, index, length)
    State.put_register(state, target, chars)
  end

  def reverse(chars, index, length) do
    available = length(chars) - index
    actual_length = min(length, available)

    {before_section, rest} = Enum.split(chars, index)
    {target_section, after_section} = Enum.split(rest, actual_length)
    before_section ++ Enum.reverse(target_section) ++ after_section
  end
end
