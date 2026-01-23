defmodule Mangle.Instructions.NotTest do
  use ExUnit.Case

  alias Mangle.VM.State
  import Mangle.ProgHelper

  describe "Test the not instruction truth table" do
    test "not false" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), false)
        |> Mangle.Instructions.Not.execute([f_register(0)])

      {value, _} = State.get_register(state, f_register(0))
      assert true == value
    end

    test "not true" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), true)
        |> Mangle.Instructions.Not.execute([f_register(0)])

      {value, _} = State.get_register(state, f_register(0))
      assert false == value
    end
  end
end
