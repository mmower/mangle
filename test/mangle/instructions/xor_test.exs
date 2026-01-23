defmodule Mangle.Instructions.XorTest do
  use ExUnit.Case

  alias Mangle.VM.State
  import Mangle.ProgHelper

  describe "Test the xor instruction truth table" do
    test "xor false, false is false" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), false)
        |> State.put_register(f_register(1), false)
        |> Mangle.Instructions.Xor.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert false == value
    end

    test "test xor false, true is true" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), false)
        |> State.put_register(f_register(1), true)
        |> Mangle.Instructions.Xor.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert true == value
    end

    test "xor true, false is true" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), true)
        |> State.put_register(f_register(1), false)
        |> Mangle.Instructions.Xor.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert true == value
    end

    test "xor true, true is false" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), true)
        |> State.put_register(f_register(1), true)
        |> Mangle.Instructions.Xor.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert false == value
    end
  end
end
