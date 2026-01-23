defmodule Mangle.Instructions.LteTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Instructions.Lte
  import Mangle.ProgHelper

  describe "Test the Lt instruction" do
    test "lte i0, val" do
      state = State.from_word("") |> State.put_register(i_register(0), 100)

      new_state = Lte.execute(state, [i_register(0), i_value(50)])
      assert false == new_state.vm_flag

      new_state = Lte.execute(state, [i_register(0), i_value(100)])
      assert true == new_state.vm_flag

      new_state = Lte.execute(state, [i_register(0), i_value(150)])
      assert true == new_state.vm_flag
    end

    test "lte i0, iX" do
      state =
        State.from_word("")
        |> State.put_register(i_register(0), 100)
        |> State.put_register(i_register(1), 50)
        |> State.put_register(i_register(2), 100)
        |> State.put_register(i_register(3), 150)

      new_state = Lte.execute(state, [i_register(0), i_register(1)])
      assert false == new_state.vm_flag

      new_state = Lte.execute(state, [i_register(0), i_register(2)])
      assert true == new_state.vm_flag

      new_state = Lte.execute(state, [i_register(0), i_register(3)])
      assert true == new_state.vm_flag
    end
  end
end
