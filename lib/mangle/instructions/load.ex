defmodule Mangle.Instructions.Load do
  @moduledoc """
  Implements the `load` instruction to load a value into a register.

  # Syntax
  - `load i0, 5` # integer literal
  - `load i0, c` # another register
  - `load i0, s0.len` # length property
  - `load c, w.li` # last index property
  - `load w, in` # string register to string register
  - `load tv, "aeiou"` # string into table register:
  - `load tv, {a:2.93, e:4.54}` # frequency map into table register:
  - `load r, 42` # integer seed into random register:
  - `load r, "foobar"` # string seed into random register:
  - `load f0, true` # boolean literal into flag register
  - `load f0, 1` # integer coerced to boolean (0 -> false, non-zero -> true)
  - `load f0, cf` # copy vm_flag into flag register

  # Operation
  Loads a value into a register. For flag registers, values are coerced
  to booleans: 0 becomes false, any non-zero integer becomes true.
  """
  @behaviour Mangle.Instruction

  alias Mangle.FSMMatcher
  alias Mangle.VM.State
  alias Mangle.CharTable

  import Mangle.Guards

  @impl true
  def opcode, do: :load

  @doc """
  load tv, "aeiou"
  load r, "foo"
  load r, w
  """
  @impl true
  def execute(%State{} = state, [target, source]) when is_table_register(target) do
    with {value, state} <- State.resolve_value(state, source),
         {:ok, char_table} <- CharTable.build(value) do
      State.put_register(state, target, char_table)
    else
      {:error, reason} ->
        %State{state | error: reason}
    end
  end

  # Special case: load w, in - sets chars from input word
  def execute(%State{} = state, [{:register, :string, :word}, {:register, :string, :in}]) do
    State.load_word_buffer(state)
  end

  # When loading from a table register into an index register we might end up
  # with a di- or tri-graph rather than a single character. In this case we'll
  # randomly select which character to use
  def execute(%State{} = state, [{:register, :index, _} = target, {:register, :table, _} = source]) do
    {value, state} = State.resolve_value(state, source)

    {char, state} =
      case value do
        {_c1, _c2, _c3} = trigraph ->
          {idx, state} = State.get_random(state)
          idx = rem(idx, 3)
          {elem(trigraph, idx), state}

        {_c1, _c2} = digraph ->
          {idx, state} = State.get_random(state)
          idx = rem(idx, 2)
          {elem(digraph, idx), state}

        c ->
          {c, state}
      end

    State.put_register(state, target, char)
  end

  def execute(%State{} = state, [
        {:register, :match, _} = register,
        value
      ]) do
    {matcher, state} = State.get_register(state, register)
    {chars, state} = State.resolve_value(state, value)
    State.put_register(state, register, FSMMatcher.insert(matcher, chars))
  end

  # Load into flag register with boolean coercion
  # 0 -> false, non-zero -> true, booleans pass through
  def execute(%State{} = state, [{:register, :flag, _} = target, source]) do
    {value, state} = State.resolve_value(state, source)
    State.put_register(state, target, to_boolean(value))
  end

  def execute(%State{} = state, [target, source]) do
    {value, state} = State.resolve_value(state, source)
    State.put_register(state, target, value)
  end

  defp to_boolean(true), do: true
  defp to_boolean(false), do: false
  defp to_boolean(0), do: false
  defp to_boolean(n) when is_integer(n), do: true
end
