defmodule Mangle.VM.VMContext do
  @moduledoc """
  A VMContext encodes the VMState, the next instruction to be executed and
  any metadata that an interceptor wants to be able to access in the
  after_execute callback context.
  """
  defstruct status: :ok,
            program: nil,
            before_interceptors: [],
            after_interceptors: [],
            state: nil,
            options: %{},
            instruction: nil,
            prefixes: [],
            suffixes: [],
            meta: %{}

  alias Mangle.VM.State
  alias Mangle.Program

  @type interceptor :: (%__MODULE__{} -> %__MODULE__{})

  @type t :: %__MODULE__{
          status: :ok | {:error, any()},
          program: Program.t(),
          before_interceptors: [interceptor()],
          after_interceptors: [interceptor()],
          options: map(),
          state: State.t(),
          instruction: tuple(),
          prefixes: list(),
          suffixes: list(),
          meta: map()
        }
end
