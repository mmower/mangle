defmodule Mangle.Instructions.Testf do
  @moduledoc """
  Tests a boolean flag and sets the VM flag accordingly.

  Sets the VM flag to `:ok` if the boolean flag is true,
  or `:fail` if the boolean flag is false.

  ## Options

  - `:flag` - The flag to test (required): :f0, :f1, :f2, or :f3

  ## Examples

      iex> state = Mangle.VM.State.from_word("test") |> Mangle.VM.State.put_flag(:f0, true)
      iex> result = Mangle.Instructions.TestFlag.execute(state, flag: :f0)
      iex> result.flag
      :ok

      iex> state = Mangle.VM.State.from_word("test") |> Mangle.VM.State.put_flag(:f0, false)
      iex> result = Mangle.Instructions.TestFlag.execute(state, flag: :f0)
      iex> result.flag
      :fail
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  import Mangle.Guards

  @impl true
  def opcode, do: :testf

  @impl true
  def execute(%State{} = state, [register]) when is_flag_register(register) do
    {flag_value, %State{} = state} = State.get_register(state, register)
    %State{state | vm_flag: flag_value}
  end
end
