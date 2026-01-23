defmodule Mangle.Instructions.Log do
  @moduledoc """
  Implements the `log` instruction that outputs debugging information about
  a value using `IO.inspect`.

  ## Syntax

      log VALUE

  ## Examples

      log i0        # log integer register value
      log w.len     # log word length
      log s0        # log string register contents
      log c         # log cursor position
      log f0        # log flag register value
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  import Mangle.Describe

  @impl true
  def opcode, do: :log

  @impl true
  def execute(%State{} = state, [target]) do
    {value, state} = State.resolve_value(state, target)
    IO.inspect(value, label: describe_argument(target))
    state
  end
end
