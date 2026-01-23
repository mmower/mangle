defmodule Mangle.Instructions.ShuffleTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner

  import Mangle.ProgHelper

  describe "Test the shuffle instruction" do
    test "shuffle w" do
      source = """
      start:
        load r, "zaphod"
        load w, "beeblebrox"
        shuffle w
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, w_register())
      assert ~c"eeblxroebb" == str
    end

    test "shuffle w, idx, len" do
      source = """
      start:
        load r, "zaphod"
        load w, "beeblebrox"
        load i0, w.len
        sub i0, 4
        shuffle w, 2, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, w_register())
      assert ~c"beebrbelox" == str
    end
  end
end
