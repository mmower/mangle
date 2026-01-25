defmodule Mangle.Instructions.JmpTableTest do
  use ExUnit.Case

  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner
  alias Mangle.VM.State
  alias Mangle.VM.VMContext

  import Mangle.ProgHelper

  describe "Test jmp_table" do
    test "uses register for label" do
      source = """
      start:
        load i0, 4 # loop counter, run 4 times
        load i1, -1

      test:
        eq i0, 0
        jmp_ok done
        inc i1
        jmp_table i1, zero, one, two, three

      zero:
        insert w, w.len, "a"
        loop i0, test

      one:
        insert w, w.len, "b"
        loop i0, test

      two:
        insert w, w.len, "c"
        loop i0, test

      three:
        insert w, w.len, "d"
        loop i0, test

      done:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert %VMContext{status: :ok, state: state} = Runner.run(program, "")
      assert {~c"abcd", _state} = State.get_register(state, w_register())
    end
  end
end
