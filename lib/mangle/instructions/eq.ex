defmodule Mangle.Instructions.Eq do
  @moduledoc """
  Implments the `eq` instruction to compare values.

  # Syntax
    eq i1, 0        # compare value in i1 with 0
    eq w, s2        # compare string w with s2

  # Operation
  If the two values are equal set the vm_flag to true, otherwise false.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  import Mangle.Guards

  @impl true
  def opcode, do: :eq

  @impl true
  def execute(%State{} = state, [register, {type, value}])
      when is_index_register(register) and type in [:char, :integer] do
    {reg_value, %State{} = state} = State.get_register(state, register)
    %State{state | vm_flag: reg_value == value}
  end

  def execute(%State{} = state, [register, property])
      when is_index_register(register) and is_index_prop(property) do
    {reg_value, %State{} = state} = State.get_register(state, register)
    {prop_value, %State{} = state} = State.resolve_value(state, property)
    %State{state | vm_flag: reg_value == prop_value}
  end

  def execute(%State{} = state, [register_1, register_2])
      when is_index_register(register_1) and is_index_register(register_2) do
    {reg_1_value, %State{} = state} = State.get_register(state, register_1)
    {reg_2_value, %State{} = state} = State.get_register(state, register_2)
    %State{state | vm_flag: reg_1_value == reg_2_value}
  end

  def execute(%State{} = state, [register, {:string, value}]) when is_string_register(register) do
    {reg_value, %State{} = state} = State.get_register(state, register)
    %State{state | vm_flag: reg_value == value}
  end

  def execute(%State{} = state, [register_1, register_2])
      when is_string_register(register_1) and is_string_register(register_2) do
    {reg_1_value, %State{} = state} = State.get_register(state, register_1)
    {reg_2_value, %State{} = state} = State.get_register(state, register_2)
    %State{state | vm_flag: reg_1_value == reg_2_value}
  end
end
