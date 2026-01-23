defmodule Mangle.Instructions.AddTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.Instructions.Add
  alias Mangle.VM.State

  import Mangle.ProgHelper

  describe "Test add instruction" do
    test "adds positive integer to register" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)

      result = Add.execute(state, [i_register(0), i_value(5)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 15
    end

    test "adds negative integer to register" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)

      result = Add.execute(state, [i_register(0), i_value(-3)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 7
    end

    test "add two registers" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)
        |> State.put_register(i_register(1), 10)

      result = Add.execute(state, [i_register(0), i_register(1)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 20
    end

    test "adds zero to register" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 42)

      result = Add.execute(state, [i_register(0), i_value(0)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 42
    end

    test "handles large numbers" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 1_000_000)

      result = Add.execute(state, [i_register(0), i_value(2_000_000)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 3_000_000
    end
  end

  describe "clamp c register" do
    test "cursor register clamps when result exceeds word length" do
      state =
        State.from_word("test")
        |> State.load_word_buffer()
        |> State.put_register(c_register(), 2)

      # "test" has length 4, so adding 10 should clamp to 4
      result = Add.execute(state, [c_register(), i_value(10)])

      {value, _} = State.get_register(result, c_register())
      assert value == 4
    end
  end

  describe "add with property values" do
    test "adds word length property" do
      state =
        State.from_word("Hello")
        |> State.load_word_buffer()
        |> State.put_register(i_register(0), 10)

      result = Add.execute(state, [i_register(0), len_prop(w_register())])

      {value, _} = State.get_register(result, i_register(0))
      # "Hello" has length 5, 10 + 5 = 15
      assert value == 15
    end

    test "adds word last index property" do
      state =
        State.from_word("Hello")
        |> State.load_word_buffer()
        |> State.put_register(i_register(0), 10)

      result = Add.execute(state, [i_register(0), li_prop(w_register())])

      {value, _} = State.get_register(result, i_register(0))
      # "Hello" has length 5, last index is 4, 10 + 4 = 14
      assert value == 14
    end

    test "adds string register length property" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 5)
        |> State.put_register(s_register(0), ~c"abc")

      result = Add.execute(state, [i_register(0), len_prop(s_register(0))])

      {value, _} = State.get_register(result, i_register(0))
      # s0 has length 3, 5 + 3 = 8
      assert value == 8
    end

    test "adds empty word length" do
      state =
        State.from_word("")
        |> State.load_word_buffer()
        |> State.put_register(i_register(0), 10)

      result = Add.execute(state, [i_register(0), len_prop(w_register())])

      {value, _} = State.get_register(result, i_register(0))
      # Empty word has length 0
      assert value == 10
    end
  end
end
