defmodule Mangle.Instructions.LoopTest do
  use ExUnit.Case

  alias Mangle.VM.State
  alias Mangle.VM.Runner
  alias Mangle.Parser
  alias Mangle.Program
  import Mangle.ProgHelper

  describe "Test the loop instruction" do
    test "loop with counter" do
      source = """
      start:
        load i0, 1
        load i1, 2
        load i2, 7

      mul:
        mul i0, i1
        loop i2, mul

        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {value, _} = State.get_register(state, i_register(0))
      assert 128 == value
    end
  end
end
