defmodule Mangle.Instructions.Neq do
  @moduledoc """
  Sets flag to :ok if register equals value, :fail otherwise.

  ## Options

  - `:register` - The register to compare (required, e.g., :r0)
  - `:value` - The value to compare against: integer, register, or :len (required)

  ## Example

      iex> state = %Mangle.VM.State{registers: %{r0: 5}, flag: :fail}
      iex> result = Mangle.Instructions.Eq.execute(state, register: :r0, value: 5)
      iex> result.flag
      :ok
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  import Mangle.Guards

  @impl true
  def opcode, do: :neq

  @impl true
  def execute(%State{} = state, [register, {type, value}])
      when is_index_register(register) and type in [:char, :integer] do
    {reg_value, %State{} = state} = State.get_register(state, register)
    %State{state | vm_flag: reg_value != value}
  end

  def execute(%State{} = state, [register_1, register_2])
      when is_index_register(register_1) and is_index_register(register_2) do
    {reg_1_value, %State{} = state} = State.get_register(state, register_1)
    {reg_2_value, %State{} = state} = State.get_register(state, register_2)
    %State{state | vm_flag: reg_1_value != reg_2_value}
  end

  def execute(%State{} = state, [register, {:string, value}]) when is_string_register(register) do
    {reg_value, %State{} = state} = State.get_register(state, register)
    %State{state | vm_flag: reg_value != value}
  end

  def execute(%State{} = state, [register_1, register_2])
      when is_string_register(register_1) and is_string_register(register_2) do
    {reg_1_value, %State{} = state} = State.get_register(state, register_1)
    {reg_2_value, %State{} = state} = State.get_register(state, register_2)
    %State{state | vm_flag: reg_1_value != reg_2_value}
  end
end
