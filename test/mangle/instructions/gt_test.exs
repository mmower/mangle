defmodule Mangle.Instructions.GtTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Instructions.Gt

  import Mangle.ProgHelper

  describe "Test the Gt instruction" do
    test "gt i0, val" do
      state = State.from_word("") |> State.put_register(i_register(0), 100)

      new_state = Gt.execute(state, [i_register(0), i_value(50)])
      assert true == new_state.vm_flag

      new_state = Gt.execute(state, [i_register(0), i_value(100)])
      assert false == new_state.vm_flag
    end

    test "gt i0, iX" do
      state =
        State.from_word("")
        |> State.put_register(i_register(0), 100)
        |> State.put_register(i_register(1), 50)
        |> State.put_register(i_register(2), 100)

      new_state = Gt.execute(state, [i_register(0), i_register(1)])
      assert true == new_state.vm_flag

      new_state = Gt.execute(state, [i_register(0), i_register(2)])
      assert false == new_state.vm_flag
    end
  end
end
