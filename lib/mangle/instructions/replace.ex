defmodule Mangle.Instructions.Replace do
  @moduledoc """
  Replaces a character in a string register at a specified position.

  When replacing with a digraph or trigraph from a table register, the full
  grapheme is inserted (word grows by 1 or 2 characters respectively).

  When replacing in the word buffer (w), the case mask is preserved at that position.
  The new character adopts the case of the position it's placed at.

  ## Examples
      replace w, 0, 'a'       # replace first character with 'a'
      replace s0, s0.li, 'x' # replace last character in s0 with 'x'
      replace w, 0, ta       # if ta={sh:1}, "cat" becomes "shat"
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State
  alias Mangle.Utils.Case

  @impl true
  def opcode, do: :replace

  @impl true
  def execute(%State{} = state, [target, index_spec, source]) do
    {index, state} = State.resolve_value(state, index_spec)
    {grapheme, state} = State.resolve_value(state, source)
    replace(state, target, index, grapheme)
  end

  # Single character replacement
  defp replace(%State{chars: chars} = state, {:register, :string, :word}, index, char)
       when is_integer(char) do
    new_chars = List.replace_at(chars, index, Case.lowercase(char))
    %State{state | chars: new_chars}
  end

  # Digraph replacement - delete char at index, insert both chars
  defp replace(%State{chars: chars} = state, {:register, :string, :word}, index, {c1, c2}) do
    new_chars =
      chars
      |> List.delete_at(index)
      |> List.insert_at(index, Case.lowercase(c1))
      |> List.insert_at(index + 1, Case.lowercase(c2))

    %State{state | chars: new_chars}
  end

  # Trigraph replacement - delete char at index, insert all three chars
  defp replace(%State{chars: chars} = state, {:register, :string, :word}, index, {c1, c2, c3}) do
    new_chars =
      chars
      |> List.delete_at(index)
      |> List.insert_at(index, Case.lowercase(c1))
      |> List.insert_at(index + 1, Case.lowercase(c2))
      |> List.insert_at(index + 2, Case.lowercase(c3))

    %State{state | chars: new_chars}
  end

  # String register - single character
  defp replace(state, {:register, :string, _index} = register, index, char)
       when is_integer(char) do
    {chars, state} = State.get_register(state, register)
    new_chars = List.replace_at(chars, index, Case.lowercase(char))
    State.put_register(state, register, new_chars)
  end

  # String register - digraph
  defp replace(state, {:register, :string, _index} = register, index, {c1, c2}) do
    {chars, state} = State.get_register(state, register)

    new_chars =
      chars
      |> List.delete_at(index)
      |> List.insert_at(index, Case.lowercase(c1))
      |> List.insert_at(index + 1, Case.lowercase(c2))

    State.put_register(state, register, new_chars)
  end

  # String register - trigraph
  defp replace(state, {:register, :string, _index} = register, index, {c1, c2, c3}) do
    {chars, state} = State.get_register(state, register)

    new_chars =
      chars
      |> List.delete_at(index)
      |> List.insert_at(index, Case.lowercase(c1))
      |> List.insert_at(index + 1, Case.lowercase(c2))
      |> List.insert_at(index + 2, Case.lowercase(c3))

    State.put_register(state, register, new_chars)
  end
end
