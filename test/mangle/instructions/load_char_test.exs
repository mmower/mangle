defmodule Mangle.Instructions.LoadCharTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner

  describe "Test the load_char instruction" do
    test "load_char i0, w, 0" do
      source = """
      start:
        load w, "alpha"
        load_char i0, w, 0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert is_nil(state.error)
      {char, _} = State.get_register(state, {:register, :index, 0})
      assert 97 == char
    end

    test "load_char i1, s1, s1.li" do
      source = """
      start:
        load s1, "alphe"
        load_char i1, s1, s1.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert is_nil(state.error)
      {char, _} = State.get_register(state, {:register, :index, 1})
      assert 101 == char
    end
  end
end
