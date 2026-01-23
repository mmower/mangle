defmodule Mangle.Instructions.EqTest do
  use ExUnit.Case

  alias Mangle.VM.State
  alias Mangle.Instructions.Eq
  import Mangle.ProgHelper

  describe "eq with cursor and property" do
    test "eq c, w.len sets flag true when cursor equals word length" do
      state =
        State.from_word("hello")
        |> State.load_word_buffer()
        |> State.put_register(c_register(), 5)

      new_state = Eq.execute(state, [c_register(), len_prop(w_register())])
      assert new_state.vm_flag == true
    end

    test "eq c, w.len sets flag false when cursor does not equal word length" do
      state =
        State.from_word("hello")
        |> State.load_word_buffer()
        |> State.put_register(c_register(), 3)

      new_state = Eq.execute(state, [c_register(), len_prop(w_register())])
      assert new_state.vm_flag == false
    end
  end
end
