defmodule Mangle.VM.StateTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  import Mangle.ProgHelper

  # Generator for lowercase ASCII letters
  def lowercase_letter, do: integer(?a, ?z)

  # Generator for a word (non-empty string of letters)
  def word do
    let chars <- non_empty(list(lowercase_letter())) do
      List.to_string(chars)
    end
  end

  # Generator for any word including empty
  def word_or_empty do
    let chars <- list(lowercase_letter()) do
      List.to_string(chars)
    end
  end

  describe "from_word/1" do
    property "round-trip: to_word(from_word(word)) == word" do
      forall w <- word_or_empty() do
        State.to_word(State.from_word(w) |> State.load_word_buffer()) == w
      end
    end

    property "chars and case_mask have same length as word" do
      forall w <- word() do
        state = State.from_word(w) |> State.load_word_buffer()

        length(state.chars) == String.length(w)
      end
    end

    test "initializes rand_state with system entropy" do
      state = State.from_word("test")
      assert state.rand_state != nil
    end

    test "each call produces unique rand_state for different random sequences" do
      # Create multiple states and verify they produce different random values
      states = for _ <- 1..10, do: State.from_word("")

      random_values =
        Enum.map(states, fn state ->
          {value, _} = State.get_register(state, r_register())
          value
        end)

      # All values should be unique (extremely unlikely to collide with proper seeding)
      assert length(Enum.uniq(random_values)) == length(random_values)
    end
  end

  describe "struct defaults" do
    test "default struct has empty lists and zero positions" do
      state = %State{}
      assert [] == state.chars
      assert false == state.vm_flag
      assert 0 == state.pc

      assert {0, _} = State.get_register(state, c_register())

      for i <- 0..9 do
        assert {0, _} = State.get_register(state, i_register(i))
        assert {[], _} = State.get_register(state, s_register(i))
        assert {false, _} = State.get_register(state, f_register(i))
        assert {%Mangle.FSMMatcher.FSM{}, _} = State.get_register(state, m_register(i))
      end
    end

    test "empty word creates valid state" do
      state = State.from_word("")
      assert state.chars == []
      assert State.to_word(state) == ""
    end
  end

  describe "Test random register (r)" do
    property "reading r returns a non-negative integer" do
      forall seed <- non_neg_integer() do
        state = State.from_word("test")
        state = State.put_register(state, r_register(), seed)
        {value, _new_state} = State.get_register(state, r_register())
        is_integer(value) and value >= 0
      end
    end

    property "reading r multiple times gives different values" do
      forall seed <- non_neg_integer() do
        state = State.from_word("test")
        state = State.put_register(state, r_register(), seed)
        {value1, state} = State.get_register(state, r_register())
        {value2, _state} = State.get_register(state, r_register())
        # With overwhelming probability, consecutive values differ
        # (extremely rare collision possible, so we check the state changed)
        value1 != value2 or seed == 0
      end
    end

    property "same seed produces same sequence" do
      forall seed <- pos_integer() do
        state1 = State.from_word("test") |> State.put_register(r_register(), seed)
        state2 = State.from_word("test") |> State.put_register(r_register(), seed)

        {val1a, state1} = State.get_register(state1, r_register())
        {val1b, _state1} = State.get_register(state1, r_register())

        {val2a, state2} = State.get_register(state2, r_register())
        {val2b, _state2} = State.get_register(state2, r_register())

        val1a == val2a and val1b == val2b
      end
    end

    property "different seeds produce different first values (with high probability)" do
      forall {seed1, seed2} <- {pos_integer(), pos_integer()} do
        implies seed1 != seed2 do
          state1 = State.from_word("test") |> State.put_register(r_register(), seed1)
          state2 = State.from_word("test") |> State.put_register(r_register(), seed2)

          {val1, _} = State.get_register(state1, r_register())
          {val2, _} = State.get_register(state2, r_register())

          val1 != val2
        end
      end
    end

    test "reading r returns value and updated state tuple" do
      state = State.from_word("test")
      state = State.put_register(state, r_register(), 12345)
      result = State.get_register(state, r_register())
      assert {value, new_state} = result
      assert is_integer(value)
      assert %State{} = new_state
    end

    test "regular registers return tuple with unchanged state" do
      state = State.from_word("test")
      state = State.put_register(state, i_register(0), 42)
      assert {42, ^state} = State.get_register(state, i_register(0))
    end

    test "string seed produces reproducible sequence" do
      state1 = State.from_word("test") |> State.put_register(r_register(), ~c"foobar")
      state2 = State.from_word("test") |> State.put_register(r_register(), ~c"foobar")

      {val1a, state1} = State.get_register(state1, r_register())
      {val1b, _state1} = State.get_register(state1, r_register())

      {val2a, state2} = State.get_register(state2, r_register())
      {val2b, _state2} = State.get_register(state2, r_register())

      assert val1a == val2a
      assert val1b == val2b
    end

    test "different string seeds produce different sequences" do
      state1 = State.from_word("test") |> State.put_register(r_register(), ~c"foobar")
      state2 = State.from_word("test") |> State.put_register(r_register(), ~c"bazqux")

      {val1, _} = State.get_register(state1, r_register())
      {val2, _} = State.get_register(state2, r_register())

      assert val1 != val2
    end

    property "string seeds are reproducible" do
      forall seed_string <- utf8() do
        seed_chars = String.to_charlist(seed_string)
        state1 = State.from_word("test") |> State.put_register(r_register(), seed_chars)
        state2 = State.from_word("test") |> State.put_register(r_register(), seed_chars)

        {val1, _} = State.get_register(state1, r_register())
        {val2, _} = State.get_register(state2, r_register())

        val1 == val2
      end
    end

    property "string and integer seeds can both be used" do
      forall {int_seed, str_seed} <- {pos_integer(), utf8()} do
        state_int = State.from_word("test") |> State.put_register(r_register(), int_seed)

        state_str =
          State.from_word("test")
          |> State.put_register(r_register(), String.to_charlist(str_seed))

        {val_int, _} = State.get_register(state_int, r_register())
        {val_str, _} = State.get_register(state_str, r_register())

        is_integer(val_int) and val_int >= 0 and
          is_integer(val_str) and val_str >= 0
      end
    end
  end

  describe "resolve_value/2" do
    test "resolves integer directly" do
      state = State.from_word("Hello")
      assert {42, ^state} = State.resolve_value(state, i_value(42))
    end

    test "resolves .len to word length" do
      state = State.from_word("Hello") |> State.load_word_buffer()
      assert {5, ^state} = State.resolve_value(state, len_prop(w_register()))
    end

    test "resolves .li to length - 1" do
      state = State.from_word("Hello") |> State.load_word_buffer()
      assert {4, ^state} = State.resolve_value(state, li_prop(w_register()))
    end

    test "resolves .li to 0 for single character" do
      state = State.from_word("A") |> State.load_word_buffer()
      assert {0, ^state} = State.resolve_value(state, li_prop(w_register()))
    end

    test "resolves :last_index to 0 for empty word" do
      state = State.from_word("")
      assert {0, ^state} = State.resolve_value(state, li_prop(w_register()))
    end

    test "resolves register to its value" do
      state = State.from_word("Hello") |> State.put_register(i_register(0), 10)
      assert {10, ^state} = State.resolve_value(state, i_register(0))
    end

    property ".li equals .len - 1 for non-empty words" do
      forall w <- word() do
        state = State.from_word(w) |> State.load_word_buffer()
        {len, _} = State.resolve_value(state, len_prop(w_register()))
        {last_index, _} = State.resolve_value(state, li_prop(w_register()))
        last_index == max(0, len - 1)
      end
    end

    test "resolves w to current word string" do
      state = State.from_word("Hello") |> State.load_word_buffer()
      assert {~c"hello", ^state} = State.resolve_value(state, w_register())
    end

    test "resolves w to empty string for empty word" do
      state = State.from_word("")
      assert {~c"", ^state} = State.resolve_value(state, w_register())
    end

    test "in.len property (binary)" do
      state = State.from_word("fishtank")
      assert {8, ^state} = State.resolve_value(state, len_prop(in_register()))
    end

    test "in.li property (binary)" do
      state = State.from_word("fishtank")
      assert {7, ^state} = State.resolve_value(state, li_prop(in_register()))
    end

    test "resolves w reflects current state after modifications" do
      # Start with Hello, delete first char to get "ello"
      state = State.from_word("Hello")
      # Manually modify chars to simulate del_char at position 0
      modified_state = %{
        state
        | chars: [?e, ?l, ?l, ?o]
      }

      assert {~c"ello", ^modified_state} = State.resolve_value(modified_state, w_register())
    end

    property "w round-trips through from_word" do
      forall w <- word_or_empty() do
        state = State.from_word(w) |> State.load_word_buffer()
        {word_val, _} = State.resolve_value(state, w_register())
        word_val == w |> String.downcase() |> String.to_charlist()
      end
    end
  end

  describe "call_stack" do
    test "new state has empty call_stack" do
      state = State.from_word("test")
      assert state.call_stack == []
    end

    test "default struct has empty call_stack" do
      state = %State{}
      assert state.call_stack == []
    end

    test "new state has default max_stack_depth of 256" do
      state = State.from_word("test")
      assert state.max_stack_depth == 256
    end

    test "default struct has max_stack_depth of 256" do
      state = %State{}
      assert state.max_stack_depth == 256
    end

    test "from_word accepts max_stack_depth option" do
      state = State.from_word("test") |> State.set_max_call_stack_depth(100)
      assert state.max_stack_depth == 100
    end

    test "from_word with max_stack_depth still initializes other fields" do
      state =
        State.from_word("hello") |> State.set_max_call_stack_depth(50) |> State.load_word_buffer()

      assert state.max_stack_depth == 50
      assert state.chars == [?h, ?e, ?l, ?l, ?o]
      assert state.call_stack == []
    end
  end

  describe "char_tables" do
    alias Mangle.CharTable

    test "default char_tables is empty map" do
      state = %State{}
      assert state.char_tables == %{}
    end

    test "stores table by name" do
      {:ok, table} = CharTable.from_string("aeiou")
      state = State.from_word("test")
      state = State.put_register(state, t_register(:v), table)
      {:ok, char_table} = State.get_char_table(state, :v)
      assert table == char_table
    end

    test "get_char_table retrieves stored table" do
      {:ok, table} = CharTable.from_string("aeiou")
      state = State.from_word("test") |> State.put_register(t_register(:v), table)
      assert {:ok, ^table} = State.get_char_table(state, :v)
    end

    test "get_char_table returns error for uninitialized table" do
      state = State.from_word("test")
      assert :error = State.get_char_table(state, :v)
    end

    property "put then get returns same table for any valid name" do
      forall letter <- integer(?a, ?z) do
        table_id = String.to_atom(<<letter>>)
        {:ok, table} = CharTable.from_string("abc")
        state = State.from_word("test") |> State.put_register(t_register(table_id), table)
        {:ok, retrieved} = State.get_char_table(state, table_id)
        retrieved == table
      end
    end
  end

  describe "comment" do
    test "default comment is empty string" do
      state = %State{}
      assert state.comment == ""
    end

    test "from_word initializes comment to empty string" do
      state = State.from_word("hello")
      assert state.comment == ""
    end
  end

  describe "in register (input word)" do
    test "from_word stores input word in input_word field" do
      state = State.from_word("hello")
      assert state.input_word == "hello"
    end

    test "get_register returns input_word" do
      state = State.from_word("test")
      {value, _state} = State.get_register(state, in_register())
      assert value == "test"
    end

    test "in is read-only - put_register sets error" do
      state = State.from_word("test")
      new_state = State.put_register(state, in_register(), s_value("other"))
      assert new_state.error =~ "read-only"
      assert new_state.error =~ "register"
    end

    property "input_word equals original word for any input" do
      forall w <- word_or_empty() do
        state = State.from_word(w)
        state.input_word == w
      end
    end
  end

  describe ".len and .li property resolution" do
    test "w.len returns word buffer length" do
      state = State.from_word("Hello") |> State.load_word_buffer()
      {value, _state} = State.resolve_value(state, len_prop(w_register()))
      assert value == 5
    end

    test "w.len returns 0 for empty word" do
      state = State.from_word("")
      {value, _state} = State.resolve_value(state, len_prop(w_register()))
      assert value == 0
    end

    test "w.li returns last index of word buffer" do
      state = State.from_word("Hello") |> State.load_word_buffer()
      {value, _state} = State.resolve_value(state, li_prop(w_register()))
      assert value == 4
    end

    test "w.li returns 0 for single character" do
      state = State.from_word("A") |> State.load_word_buffer()
      {value, _state} = State.resolve_value(state, li_prop(w_register()))
      assert value == 0
    end

    test "w.li returns 0 for empty word" do
      state = State.from_word("")
      {value, _state} = State.resolve_value(state, li_prop(w_register()))
      assert value == 0
    end

    test "s0.len returns string register length" do
      state = State.from_word("test")
      state = State.put_register(state, s_register(0), ~c"hello")
      {value, _state} = State.resolve_value(state, len_prop(s_register(0)))
      assert value == 5
    end

    test "s0.len returns 0 for empty string register" do
      state = State.from_word("test")
      {value, _state} = State.resolve_value(state, len_prop(s_register(0)))
      assert value == 0
    end

    test "s0.li returns last index of string register" do
      state = State.from_word("test")
      state = State.put_register(state, s_register(0), ~c"world")
      {value, _state} = State.resolve_value(state, li_prop(s_register(0)))
      assert value == 4
    end

    test "s0.li returns 0 for single character string register" do
      state = State.from_word("test")
      state = State.put_register(state, s_register(0), ~c"a")
      {value, _state} = State.resolve_value(state, li_prop(s_register(0)))
      assert value == 0
    end

    test "s0.li returns 0 for empty string register" do
      state = State.from_word("test")
      {value, _state} = State.resolve_value(state, li_prop(s_register(0)))
      assert value == 0
    end

    property "w.len equals word length" do
      forall w <- word_or_empty() do
        state = State.from_word(w) |> State.load_word_buffer()
        {value, _} = State.resolve_value(state, len_prop(w_register()))
        value == String.length(w)
      end
    end

    property "w.li equals max(0, w.len - 1)" do
      forall w <- word_or_empty() do
        state = State.from_word(w) |> State.load_word_buffer()
        {len, _} = State.resolve_value(state, len_prop(w_register()))
        {li, _} = State.resolve_value(state, li_prop(w_register()))
        li == max(0, len - 1)
      end
    end

    property "string registers have correct len" do
      forall {reg, chars} <-
               {oneof([
                  s_register(0),
                  s_register(1),
                  s_register(2),
                  s_register(3),
                  s_register(4),
                  s_register(5),
                  s_register(6),
                  s_register(7),
                  s_register(8),
                  s_register(9)
                ]), list(lowercase_letter())} do
        state = State.from_word("test")
        state = State.put_register(state, reg, chars)
        {value, _} = State.resolve_value(state, len_prop(reg))
        value == length(chars)
      end
    end

    property "string registers have correct li" do
      forall {reg, chars} <-
               {oneof([
                  s_register(0),
                  s_register(1),
                  s_register(2),
                  s_register(3),
                  s_register(4),
                  s_register(5),
                  s_register(6),
                  s_register(7),
                  s_register(8),
                  s_register(9)
                ]), list(lowercase_letter())} do
        state = State.from_word("test")
        state = State.put_register(state, reg, chars)
        {value, _} = State.resolve_value(state, li_prop(reg))
        value == max(0, length(chars) - 1)
      end
    end
  end

  describe "string_registers" do
    test "get string_register retrieves charlist" do
      state = State.from_word("test")
      state = State.put_register(state, s_register(0), ~c"hello")
      {value, _state} = State.get_register(state, s_register(0))
      assert value == ~c"hello"
    end

    test "put string_register downcases uppercase chars" do
      state = State.from_word("test")
      state = State.put_register(state, s_register(0), ~c"HELLO")
      {value, _state} = State.get_register(state, s_register(0))
      assert ~c"hello" == value
    end
  end

  describe "apply_register_inits/2" do
    test "empty list returns state unchanged" do
      state = State.from_word("test")
      assert State.apply_register_inits(state, []) == state
    end

    test "initializes integer register" do
      state = State.from_word("test")
      state = State.apply_register_inits(state, [{:integer, 0, 42}])
      {value, _state} = State.get_register(state, i_register(0))
      assert value == 42
    end

    test "initializes string register as lowercase charlist" do
      state = State.from_word("test")
      state = State.apply_register_inits(state, [{:string, 0, ~c"HELLO"}])
      {value, _state} = State.get_register(state, s_register(0))
      assert value == ~c"hello"
    end

    test "initializes flag register to true" do
      state = State.from_word("test")
      state = State.apply_register_inits(state, [{:flag, 0, true}])
      {value, _state} = State.get_register(state, f_register(0))
      assert value == true
    end

    test "initializes flag register to false" do
      state = State.from_word("test")
      # First set it to true, then init to false
      state = State.put_register(state, f_register(5), true)
      state = State.apply_register_inits(state, [{:flag, 5, false}])
      {value, _state} = State.get_register(state, f_register(5))
      assert value == false
    end

    test "initializes multiple registers of different types" do
      state = State.from_word("test")

      inits = [
        {:integer, 0, 10},
        {:integer, 5, 20},
        {:string, 2, ~c"foo"},
        {:flag, 3, true}
      ]

      state = State.apply_register_inits(state, inits)

      {i0, _} = State.get_register(state, i_register(0))
      {i5, _} = State.get_register(state, i_register(5))
      {s2, _} = State.get_register(state, s_register(2))
      {f3, _} = State.get_register(state, f_register(3))

      assert i0 == 10
      assert i5 == 20
      assert s2 == ~c"foo"
      assert f3 == true
    end

    test "negative integers work" do
      state = State.from_word("test")
      state = State.apply_register_inits(state, [{:integer, 0, -5}])
      {value, _state} = State.get_register(state, i_register(0))
      assert value == -5
    end

    property "integer register inits are applied correctly" do
      forall {index, value} <- {integer(0, 9), integer()} do
        state = State.from_word("test")
        state = State.apply_register_inits(state, [{:integer, index, value}])
        {result, _} = State.get_register(state, i_register(index))
        result == value
      end
    end

    property "multiple integer register inits are all applied" do
      forall inits <- list({integer(0, 9), integer()}) do
        state = State.from_word("test")
        init_tuples = Enum.map(inits, fn {idx, val} -> {:integer, idx, val} end)
        state = State.apply_register_inits(state, init_tuples)

        # Each init should be applied (later ones overwrite earlier for same index)
        Enum.all?(init_tuples, fn {:integer, idx, _val} ->
          {result, _} = State.get_register(state, i_register(idx))
          # Find the last init for this index
          last_val =
            init_tuples
            |> Enum.filter(fn {:integer, i, _} -> i == idx end)
            |> List.last()
            |> elem(2)

          result == last_val
        end)
      end
    end
  end
end
