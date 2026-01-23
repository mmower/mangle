defmodule Mangle.Instructions.MovTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.VM.Runner
  alias Mangle.Program

  describe "Test the move instruction" do
    test "move w, 0, 1" do
      source = """
      start:
        load w, "hello"
        move w, 0, 1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"ehllo" == str
    end

    test "move w, 2, 0" do
      source = """
      start:
        load w, "hello"
        move w, 2, 0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"lhelo" == str
    end

    test "move w, 2, w.li" do
      source = """
      start:
        load w, "hello"
        move w, 0, w.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"elloh" == str
    end

    test "move s0, 0, 1" do
      source = """
      start:
        load s0, "splosh"
        move s0, 0, 1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      assert ~c"pslosh" == str
    end

    test "move s0, 2, i5" do
      source = """
      start:
        load s0, "splosh"
        load i5, 3
        move s0, 2, 1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      assert ~c"slposh" == str
    end
  end
end
