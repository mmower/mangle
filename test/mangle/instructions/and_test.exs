defmodule Mangle.Instructions.AndTest do
  use ExUnit.Case

  alias Mangle.VM.State
  import Mangle.ProgHelper

  describe "Test the and instruction truth table" do
    test "and false, false" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), false)
        |> State.put_register(f_register(1), false)
        |> Mangle.Instructions.And.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert false == value
    end

    test "and false, true" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), false)
        |> State.put_register(f_register(1), true)
        |> Mangle.Instructions.And.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert false == value
    end

    test "and true, false" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), true)
        |> State.put_register(f_register(1), false)
        |> Mangle.Instructions.And.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert false == value
    end

    test "and true, true" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), true)
        |> State.put_register(f_register(1), true)
        |> Mangle.Instructions.And.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert true == value
    end
  end
end
