defmodule Mangle.Instructions.IncTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.Instructions.Inc
  alias Mangle.VM.State

  # Generators for property tests
  def lowercase_letter, do: integer(?a, ?z)

  def word do
    let chars <- non_empty(list(lowercase_letter())) do
      List.to_string(chars)
    end
  end

  describe "execute/2 with general registers" do
    test "increments r0 by one" do
      state =
        State.from_word("test")
        |> State.put_register({:register, :index, 0}, 5)

      result = Inc.execute(state, [{:register, :index, 0}])

      {value, _} = State.get_register(result, {:register, :index, 0})
      assert value == 6
    end

    test "increments from zero" do
      state = State.from_word("test")
      # r0 starts at 0 by default

      result = Inc.execute(state, [{:register, :index, 0}])

      {value, _} = State.get_register(result, {:register, :index, 0})
      assert value == 1
    end

    test "increments negative value" do
      state =
        State.from_word("test")
        |> State.put_register({:register, :index, 0}, -5)

      result = Inc.execute(state, [{:register, :index, 0}])

      {value, _} = State.get_register(result, {:register, :index, 0})
      assert value == -4
    end

    test "increments from negative one to zero" do
      state =
        State.from_word("test")
        |> State.put_register({:register, :index, 0}, -1)

      result = Inc.execute(state, [{:register, :index, 0}])

      {value, _} = State.get_register(result, {:register, :index, 0})
      assert value == 0
    end

    test "increments r7" do
      state =
        State.from_word("test")
        |> State.put_register({:register, :index, 7}, 100)

      result = Inc.execute(state, [{:register, :index, 7}])

      {value, _} = State.get_register(result, {:register, :index, 7})
      assert value == 101
    end

    test "increments large number" do
      state =
        State.from_word("test")
        |> State.put_register({:register, :index, 0}, 999_999_999)

      result = Inc.execute(state, [{:register, :index, 0}])

      {value, _} = State.get_register(result, {:register, :index, 0})
      assert value == 1_000_000_000
    end
  end

  describe "execute/2 with cursor register (wrap-around behavior)" do
    test "increments cursor normally when within bounds" do
      state =
        State.from_word("test")
        |> State.load_word_buffer()
        |> State.put_register({:register, :index, :cursor}, 1)

      result = Inc.execute(state, [{:register, :index, :cursor}])

      {value, _} = State.get_register(result, {:register, :index, :cursor})
      assert value == 2
    end

    test "increments cursor from zero" do
      state =
        State.from_word("test")
        |> State.load_word_buffer()
        |> State.put_register({:register, :index, :cursor}, 0)

      result = Inc.execute(state, [{:register, :index, :cursor}])

      {value, _} = State.get_register(result, {:register, :index, :cursor})
      assert value == 1
    end

    test "cursor wraps to zero when incremented past last index" do
      # "test" has length 4, valid indices are 0-3, cursor can be at position 4 (append position)
      # When cursor is at 4 and we increment, it should wrap to 0
      state =
        State.from_word("test")
        |> State.load_word_buffer()
        |> State.put_register({:register, :index, :cursor}, 4)

      result = Inc.execute(state, [{:register, :index, :cursor}])

      {value, _} = State.get_register(result, {:register, :index, :cursor})
      assert value == 0
    end

    test "cursor wraps on single character word" do
      # "a" has length 1, cursor can be 0 or 1
      # When cursor is at 1 and we increment, it should wrap to 0
      state =
        State.from_word("a")
        |> State.load_word_buffer()
        |> State.put_register({:register, :index, :cursor}, 1)

      result = Inc.execute(state, [{:register, :index, :cursor}])

      {value, _} = State.get_register(result, {:register, :index, :cursor})
      assert value == 0
    end

    test "cursor on empty word wraps immediately" do
      # Empty word has length 0, cursor is always 0
      # When cursor is at 0 and we increment, it should wrap back to 0
      state =
        State.from_word("")
        |> State.load_word_buffer()
        |> State.put_register({:register, :index, :cursor}, 0)

      result = Inc.execute(state, [{:register, :index, :cursor}])

      {value, _} = State.get_register(result, {:register, :index, :cursor})
      assert value == 0
    end

    test "cursor increments through all positions then wraps" do
      # "abc" has length 3, positions 0, 1, 2, 3 (append)
      state =
        State.from_word("abc")
        |> State.load_word_buffer()
        |> State.put_register({:register, :index, :cursor}, 0)

      # Increment through all positions
      state = Inc.execute(state, [{:register, :index, :cursor}])
      {value, _} = State.get_register(state, {:register, :index, :cursor})
      assert value == 1

      state = Inc.execute(state, [{:register, :index, :cursor}])
      {value, _} = State.get_register(state, {:register, :index, :cursor})
      assert value == 2

      state = Inc.execute(state, [{:register, :index, :cursor}])
      {value, _} = State.get_register(state, {:register, :index, :cursor})
      assert value == 3

      # This should wrap to 0
      state = Inc.execute(state, [{:register, :index, :cursor}])
      {value, _} = State.get_register(state, {:register, :index, :cursor})
      assert value == 0
    end
  end

  describe "execute/2 preserves other state" do
    test "preserves other registers" do
      state =
        State.from_word("test")
        |> State.put_register({:register, :index, 0}, 10)
        |> State.put_register({:register, :index, 1}, 99)
        |> State.put_register({:register, :index, 2}, 42)

      result = Inc.execute(state, [{:register, :index, 0}])

      {r1, _} = State.get_register(result, {:register, :index, 1})
      {r2, _} = State.get_register(result, {:register, :index, 2})
      assert r1 == 99
      assert r2 == 42
    end

    test "preserves word buffer" do
      state =
        State.from_word("hello")
        |> State.load_word_buffer()
        |> State.put_register({:register, :index, 0}, 10)

      result = Inc.execute(state, [{:register, :index, 0}])

      assert State.to_word(result) == "hello"
    end

    test "preserves vm_flag" do
      state =
        State.from_word("test")
        |> State.put_register({:register, :index, 0}, 10)
        |> State.set_vm_flag(true)

      result = Inc.execute(state, [{:register, :index, 0}])

      assert result.vm_flag == true
    end

    test "preserves program counter" do
      state =
        State.from_word("test")
        |> State.put_register({:register, :index, 0}, 10)

      state = %{state | pc: 5}
      result = Inc.execute(state, [{:register, :index, 0}])

      assert result.pc == 5
    end
  end

  describe "property tests" do
    property "inc always adds one to general registers" do
      forall initial <- integer() do
        state =
          State.from_word("test")
          |> State.put_register({:register, :index, 0}, initial)

        result = Inc.execute(state, [{:register, :index, 0}])

        {value, _} = State.get_register(result, {:register, :index, 0})
        value == initial + 1
      end
    end

    property "cursor register always stays within valid bounds after inc" do
      forall w <- word() do
        len = String.length(w)

        state =
          State.from_word(w)
          |> State.load_word_buffer()

        # Test incrementing from each valid position
        Enum.all?(0..len, fn pos ->
          s =
            state
            |> State.put_register({:register, :index, :cursor}, pos)

          result = Inc.execute(s, [{:register, :index, :cursor}])
          {value, _} = State.get_register(result, {:register, :index, :cursor})

          # Cursor should be in valid range [0, len]
          value >= 0 and value <= len
        end)
      end
    end

    property "inc on cursor wraps correctly at boundary" do
      forall w <- word() do
        len = String.length(w)

        state =
          State.from_word(w)
          |> State.load_word_buffer()
          |> State.put_register({:register, :index, :cursor}, len)

        result = Inc.execute(state, [{:register, :index, :cursor}])
        {value, _} = State.get_register(result, {:register, :index, :cursor})

        # When at len (append position), incrementing should wrap to 0
        value == 0
      end
    end

    property "does not modify other registers" do
      forall {initial, other} <- {integer(), integer()} do
        state =
          State.from_word("test")
          |> State.put_register({:register, :index, 0}, initial)
          |> State.put_register({:register, :index, 1}, other)

        result = Inc.execute(state, [{:register, :index, 0}])

        {r1_value, _} = State.get_register(result, {:register, :index, 1})
        r1_value == other
      end
    end
  end
end
