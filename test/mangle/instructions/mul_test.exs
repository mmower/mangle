defmodule Mangle.Instructions.MulTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.Instructions.Mul
  alias Mangle.VM.State

  import Mangle.ProgHelper

  # Generators for property tests
  def lowercase_letter, do: integer(?a, ?z)

  def word do
    let chars <- non_empty(list(lowercase_letter())) do
      List.to_string(chars)
    end
  end

  describe "execute/2 with integer values" do
    test "multiplies register by positive integer" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)

      result = Mul.execute(state, [i_register(0), i_value(3)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 30
    end

    test "multiplies register by negative integer" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)

      result = Mul.execute(state, [i_register(0), i_value(-3)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == -30
    end

    test "multiplies register by zero gives zero" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 42)

      result = Mul.execute(state, [i_register(0), i_value(0)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 0
    end

    test "multiplies register by one is identity" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 42)

      result = Mul.execute(state, [i_register(0), i_value(1)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 42
    end

    test "multiplies zero by value gives zero" do
      state = State.from_word("test")
      # r0 starts at 0 by default

      result = Mul.execute(state, [i_register(0), i_value(100)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 0
    end

    test "multiplies negative by negative gives positive" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), -5)

      result = Mul.execute(state, [i_register(0), i_value(-3)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 15
    end

    test "handles large numbers" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 1_000_000)

      result = Mul.execute(state, [i_register(0), i_value(1_000)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 1_000_000_000
    end
  end

  describe "execute/2 with different registers" do
    test "multiplies r0" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 7)

      result = Mul.execute(state, [i_register(0), i_value(6)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 42
    end

    test "multiplies r7" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(7), 10)

      result = Mul.execute(state, [i_register(7), i_value(5)])

      {value, _} = State.get_register(result, i_register(7))
      assert value == 50
    end

    test "multiplies cursor register rc" do
      state =
        State.from_word("test")
        |> State.load_word_buffer()
        |> State.put_register(c_register(), 2)

      result = Mul.execute(state, [c_register(), i_value(2)])

      {value, _} = State.get_register(result, c_register())
      assert value == 4
    end

    test "cursor register clamps when result exceeds word length" do
      state =
        State.from_word("test")
        |> State.load_word_buffer()
        |> State.put_register(c_register(), 2)

      # "test" has length 4, so 2 * 10 = 20 should clamp to 4
      result = Mul.execute(state, [c_register(), i_value(10)])

      {value, _} = State.get_register(result, c_register())
      assert value == 4
    end
  end

  describe "execute/2 with register values" do
    test "multiplies by value from another register" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 7)
        |> State.put_register(i_register(1), 6)

      result = Mul.execute(state, [i_register(0), i_register(1)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 42
    end

    test "multiplies register by itself (squaring)" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 5)

      result = Mul.execute(state, [i_register(0), i_register(0)])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 25
    end

    test "multiplies by cursor register value" do
      state =
        State.from_word("test")
        |> State.load_word_buffer()
        |> State.put_register(i_register(0), 10)
        |> State.put_register(c_register(), 3)

      result = Mul.execute(state, [i_register(0), c_register()])

      {value, _} = State.get_register(result, i_register(0))
      assert value == 30
    end
  end

  describe "execute/2 with property values" do
    test "multiplies by word length property" do
      state =
        State.from_word("Hello")
        |> State.load_word_buffer()
        |> State.put_register(i_register(0), 4)

      result = Mul.execute(state, [i_register(0), len_prop(w_register())])

      {value, _} = State.get_register(result, i_register(0))
      # "Hello" has length 5, 4 * 5 = 20
      assert value == 20
    end

    test "multiplies by word last index property" do
      state =
        State.from_word("Hello")
        |> State.load_word_buffer()
        |> State.put_register(i_register(0), 3)

      result = Mul.execute(state, [i_register(0), li_prop(w_register())])

      {value, _} = State.get_register(result, i_register(0))
      # "Hello" has length 5, last index is 4, 3 * 4 = 12
      assert value == 12
    end

    test "multiplies by string register length property" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 5)
        |> State.put_register(s_register(0), ~c"abc")

      result = Mul.execute(state, [i_register(0), len_prop(s_register(0))])

      {value, _} = State.get_register(result, i_register(0))
      # s0 has length 3, 5 * 3 = 15
      assert value == 15
    end

    test "multiplies by empty word length gives zero" do
      state =
        State.from_word("")
        |> State.load_word_buffer()
        |> State.put_register(i_register(0), 10)

      result = Mul.execute(state, [i_register(0), len_prop(w_register())])

      {value, _} = State.get_register(result, i_register(0))
      # Empty word has length 0, 10 * 0 = 0
      assert value == 0
    end
  end

  describe "execute/2 preserves other state" do
    test "preserves other registers" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)
        |> State.put_register(i_register(1), 99)
        |> State.put_register(i_register(2), 42)

      result = Mul.execute(state, [i_register(0), i_value(5)])

      {r1, _} = State.get_register(result, i_register(1))
      {r2, _} = State.get_register(result, i_register(2))
      assert r1 == 99
      assert r2 == 42
    end

    test "preserves word buffer" do
      state =
        State.from_word("hello")
        |> State.load_word_buffer()
        |> State.put_register(i_register(0), 10)

      result = Mul.execute(state, [i_register(0), i_value(5)])

      assert State.to_word(result) == "hello"
    end

    test "preserves vm_flag" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)
        |> State.set_vm_flag(true)

      result = Mul.execute(state, [i_register(0), i_value(5)])

      assert result.vm_flag == true
    end

    test "preserves program counter" do
      state =
        State.from_word("test")
        |> State.put_register(i_register(0), 10)

      state = %{state | pc: 5}
      result = Mul.execute(state, [i_register(0), i_value(5)])

      assert result.pc == 5
    end
  end

  describe "property tests" do
    property "multiplying computes correct product" do
      forall {initial, factor} <- {integer(-100, 100), integer(-100, 100)} do
        state =
          State.from_word("test")
          |> State.put_register(i_register(0), initial)

        result = Mul.execute(state, [i_register(0), i_value(factor)])

        {value, _} = State.get_register(result, i_register(0))
        value == initial * factor
      end
    end

    property "multiplying by one is identity" do
      forall initial <- integer() do
        state =
          State.from_word("test")
          |> State.put_register(i_register(0), initial)

        result = Mul.execute(state, [i_register(0), i_value(1)])

        {value, _} = State.get_register(result, i_register(0))
        value == initial
      end
    end

    property "multiplying by zero gives zero" do
      forall initial <- integer() do
        state =
          State.from_word("test")
          |> State.put_register(i_register(0), initial)

        result = Mul.execute(state, [i_register(0), i_value(0)])

        {value, _} = State.get_register(result, i_register(0))
        value == 0
      end
    end

    property "multiplication is commutative" do
      forall {a, b} <- {integer(-100, 100), integer(-100, 100)} do
        state =
          State.from_word("test")
          |> State.put_register(i_register(0), a)
          |> State.put_register(i_register(1), b)

        result1 = Mul.execute(state, [i_register(0), i_value(b)])
        result2 = Mul.execute(state, [i_register(1), i_value(a)])

        {v1, _} = State.get_register(result1, i_register(0))
        {v2, _} = State.get_register(result2, i_register(1))
        v1 == v2
      end
    end

    property "multiplying by register value from another register" do
      forall {initial, other} <- {integer(-100, 100), integer(-100, 100)} do
        state =
          State.from_word("test")
          |> State.put_register(i_register(0), initial)
          |> State.put_register(i_register(1), other)

        result = Mul.execute(state, [i_register(0), i_register(1)])

        {value, _} = State.get_register(result, i_register(0))
        value == initial * other
      end
    end

    property "does not modify source register when using register value" do
      forall {initial, other} <- {integer(), integer()} do
        state =
          State.from_word("test")
          |> State.put_register(i_register(0), initial)
          |> State.put_register(i_register(1), other)

        result = Mul.execute(state, [i_register(0), i_register(1)])

        {r1_value, _} = State.get_register(result, i_register(1))
        r1_value == other
      end
    end
  end
end
