defmodule Mangle.Instruction do
  @moduledoc """
  Behaviour for Mangle VM instructions.

  Each instruction is implemented as a module with three callbacks:
  - `opcode/0` - Returns an atom representing the opcode for the instruction
  - `execute/2` - Executes the instruction against VM state

  ## Implementing Instructions

  Instruction modules must implement the `Mangle.Instruction` behaviour:

      defmodule Mangle.Instructions.MyInstruction do
        @behaviour Mangle.Instruction

        @impl true
        def opcode, do: :opcode

        @impl true
        def execute(state, args) do
          # Transform state using args
          state
        end
      end
  """

  alias Mangle.VM.State

  @doc "Return the opcode, e.g. load, inc, match for this instruction"
  @callback opcode() :: atom()

  @doc "Execute the instruction against VM state"
  @callback execute(state :: State.t(), instruction :: [any()]) :: State.t()

  # All instruction modules - used to generate dispatch table
  @instruction_modules [
    Mangle.Instructions.Add,
    Mangle.Instructions.And,
    Mangle.Instructions.Call,
    Mangle.Instructions.CallFail,
    Mangle.Instructions.CallOk,
    Mangle.Instructions.Comment,
    Mangle.Instructions.Copy,
    Mangle.Instructions.Dec,
    Mangle.Instructions.Delete,
    Mangle.Instructions.Div,
    Mangle.Instructions.Dup,
    Mangle.Instructions.Eq,
    Mangle.Instructions.Gt,
    Mangle.Instructions.Gte,
    Mangle.Instructions.Halt,
    Mangle.Instructions.Inc,
    Mangle.Instructions.Insert,
    Mangle.Instructions.Jmp,
    Mangle.Instructions.JmpFail,
    Mangle.Instructions.JmpOk,
    Mangle.Instructions.JmpTable,
    Mangle.Instructions.Load,
    Mangle.Instructions.LoadChar,
    Mangle.Instructions.Log,
    Mangle.Instructions.Loop,
    Mangle.Instructions.Lt,
    Mangle.Instructions.Lte,
    Mangle.Instructions.Match,
    Mangle.Instructions.Mod,
    Mangle.Instructions.Move,
    Mangle.Instructions.Mul,
    Mangle.Instructions.Neq,
    Mangle.Instructions.Not,
    Mangle.Instructions.Or,
    Mangle.Instructions.Replace,
    Mangle.Instructions.Ret,
    Mangle.Instructions.Reverse,
    Mangle.Instructions.Rotl,
    Mangle.Instructions.Rotr,
    Mangle.Instructions.Shuffle,
    Mangle.Instructions.Sub,
    Mangle.Instructions.Swap,
    Mangle.Instructions.Testf,
    Mangle.Instructions.Xor
  ]

  @doc """
  Executes an instruction against a state.

  Takes an instruction tuple `{opcode, args}` and a state,
  dispatches to the appropriate module's `execute/2` callback
  using compile-time generated pattern matching.
  """
  # Generate dispatch clauses at compile time for each instruction module
  for module <- @instruction_modules do
    opcode = module.opcode()

    def execute_instruction({unquote(opcode), args}, %State{} = state) do
      unquote(module).execute(state, args)
    end
  end

  # Fallback for unknown opcodes
  def execute_instruction({opcode, _args}, %State{} = state) do
    %State{state | error: "Unknown opcode: #{inspect(opcode)}"}
  end
end
