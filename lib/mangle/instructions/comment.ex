defmodule Mangle.Instructions.Comment do
  @moduledoc """
  Implements the `comment` instruction to add a comment to the VM comment field.

  # Syntax
    comment "Starting transformation"

  # Operation
  The comment instruction allows programs to document their execution
  for debugging and explanation purposes. Each comment is appended
  to the existing comment with a newline separator.
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :comment

  @impl true
  def execute(%State{comment: comment} = state, [message]) do
    {message, %State{} = state} = State.resolve_value(state, message)
    new_comment = append_comment(comment, message)
    %State{state | comment: new_comment}
  end

  defp append_comment("", message), do: List.to_string(message)

  defp append_comment(existing, message),
    do: existing <> "\n" <> List.to_string(message)
end
