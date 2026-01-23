defmodule Mangle.Instructions.OrTest do
  use ExUnit.Case

  alias Mangle.VM.State
  import Mangle.ProgHelper

  describe "Test the or instruction truth table" do
    test "or false, false" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), false)
        |> State.put_register(f_register(1), false)
        |> Mangle.Instructions.Or.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert false == value
    end

    test "or false, true" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), false)
        |> State.put_register(f_register(1), true)
        |> Mangle.Instructions.Or.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert true == value
    end

    test "or true, false" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), true)
        |> State.put_register(f_register(1), false)
        |> Mangle.Instructions.Or.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert true == value
    end

    test "or true, true" do
      state =
        State.from_word("blast")
        |> State.load_word_buffer()
        |> State.put_register(f_register(0), true)
        |> State.put_register(f_register(1), true)
        |> Mangle.Instructions.Or.execute([f_register(0), f_register(1)])

      {value, _} = State.get_register(state, f_register(0))
      assert true == value
    end
  end
end
