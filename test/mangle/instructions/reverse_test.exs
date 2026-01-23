defmodule Mangle.Instructions.ReverseTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner

  import Mangle.ProgHelper

  describe "Test the reverse instruction" do
    test "reverse w" do
      source = """
      start:
        load w, "beeblebrox"
        reverse w
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, w_register())
      assert ~c"xorbelbeeb" == str
    end

    test "reverse w, idx, len" do
      source = """
      start:
        load w, "beeblebrox"
        load i0, w.len
        sub i0, 4
        reverse w, 2, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, w_register())
      assert ~c"berbelbeox" == str
    end
  end
end
