defmodule Mangle.Instructions.DivTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.Instructions.Div
  alias Mangle.VM.State
  import Mangle.ProgHelper

  describe "Test div instruction" do
    test "divides register by positive integer" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 20)

      result = Div.execute(state, [i_register(0), i_value(4)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 5
    end

    test "divides register by negative integer" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 20)

      result = Div.execute(state, [i_register(0), {:integer, -4}])

      {value, _} = State.get_register(result, i_register(0))
      assert value == -5
    end

    test "integer division truncates toward zero (positive)" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 7)

      result = Div.execute(state, [i_register(0), i_value(3)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 2
    end

    test "integer division truncates toward zero (negative dividend)" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), -7)

      result = Div.execute(state, [i_register(0), i_value(3)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == -2
    end

    test "divides register by one is identity" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 42)

      result = Div.execute(state, [i_register(0), i_value(1)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 42
    end

    test "divides zero by value gives zero" do
      state = State.from_word("test")
      # r0 starts at 0 by default

      result = Div.execute(state, [i_register(0), i_value(100)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 0
    end

    test "divides register by itself gives one" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 42)

      result = Div.execute(state, [i_register(0), i_value(42)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 1
    end

    test "handles large numbers" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 1_000_000_000)

      result = Div.execute(state, [i_register(0), {:integer, 1_000}])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 1_000_000
    end
  end

  describe "execute/2 divide by zero" do
    test "sets error when dividing by zero literal" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)

      result = Div.execute(state, [i_register(0), i_value(0)])

      assert result.error == "divide-by-zero"
    end

    test "sets error when dividing by zero from register" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)
        |> State.put_register(i_register(1), 0)

      result = Div.execute(state, [i_register(0), i_register(1)])

      assert result.error == "divide-by-zero"
    end

    test "does not modify register on divide by zero" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)

      result = Div.execute(state, [i_register(0), i_value(0)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 10
    end
  end
end
