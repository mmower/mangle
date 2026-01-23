defmodule Mangle.Instructions.HaltTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner

  describe "Test the halt instruction" do
    test "halt defaults to exit code 0" do
      source = """
      start:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: %State{} = state} = Runner.run(program, "")

      assert nil == state.error
      assert state.halted
      assert 0 == state.exit_code
    end

    test "halt with exit code" do
      source = """
      start:
        halt 99
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: %State{} = state} = Runner.run(program, "")

      assert nil == state.error
      assert state.halted
      assert 99 == state.exit_code
    end
  end
end
