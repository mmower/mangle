defmodule Mangle.Instructions.JmpTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Instructions.Jmp

  describe "Test the Jmp instruction" do
    test "jmp target" do
      state = State.from_word("")
      next_state = Jmp.execute(state, [{:integer, 5}])
      # Instruction sets pc-1 because runner always adds 1 after execution
      assert 4 == next_state.pc
    end
  end
end
