defmodule Mangle.Instructions.DupTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner

  import Mangle.ProgHelper

  describe "Test the dup instruction" do
    test "dup target, 0, count" do
      source = """
      start:
        load w, "hello"
        dup w, 0, 1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, w_register())
      assert ~c"hhello" == str
    end

    test "dup target, index, count" do
      source = """
      start:
        load w, "hello"
        dup w, 1, 1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, w_register())
      assert ~c"heello" == str
    end

    test "dup target, index, reg" do
      source = """
      start:
        load w, "hello"
        load i0, 3
        dup w, w.li, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, w_register())
      assert ~c"helloooo" == str
    end
  end
end
