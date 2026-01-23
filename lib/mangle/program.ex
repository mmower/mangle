defmodule Mangle.Program do
  @moduledoc """
  A Program represents a parsed list of instructions and a map of labels to
  to corresponding program counter.
  """
  defstruct instructions: [], labels: %{}

  @type t :: %__MODULE__{
          instructions: tuple(),
          labels: %{String.t() => non_neg_integer()}
        }

  def get_instruction(%__MODULE__{instructions: instructions}, pc) do
    if(pc < 0 || pc >= tuple_size(instructions)) do
      {:error, "Illegal PC #{pc}"}
    else
      elem(instructions, pc)
    end
  end
end
