defmodule Mangle.Instructions.LoadTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner
  import Mangle.ProgHelper

  describe "Test the load instruction" do
    test "load w, string" do
      source = """
      start:
        load w, "hello"
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, w_register())

      assert ~c"hello" == value
    end

    test "load s0, string" do
      source = """
      start:
        load s0, "world"
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, s_register(0))

      assert ~c"world" == value
    end

    test "load i0, int" do
      source = """
      start:
        load i0, 1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, i_register(0))
      assert 1 == value
    end

    test "load i1, i0" do
      source = """
      start:
        load i0, 42
        load i1, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, i_register(1))
      assert 42 == value
    end

    test "load cursor" do
      source = """
      start:
        load w, "hello world"
        load c, w.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, c_register())
      assert 10 == value
    end

    test "load i0, char" do
      source = """
      start:
        load i0, 'a'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, i_register(0))
      assert 97 == value
    end

    test "load r, seed && load i0, r" do
      source = """
      start:
        load r, "hello world"
        load i0, r
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, i_register(0))

      seed = "hello world" |> :erlang.phash2()
      rand_state = :rand.seed_s(:exsss, {seed, seed, seed})
      {expected_value, _} = :rand.uniform_s(1_000_000_000, rand_state)
      # Erlang random is 1-indexed
      expected_value = expected_value - 1

      assert expected_value == value
    end

    test "load tv, str" do
      source = """
      start:
        load tv, "aeiou"
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {:ok, char_table} = State.get_char_table(state, :v)

      assert match?(
               %{chars: ~c"aeiou", weights: [1.0, 1.0, 1.0, 1.0, 1.0], cumulative: _},
               char_table
             )
    end

    test "load i0, tv" do
      source = """
      start:
        load tv, "a"
        load i0, tv
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, i_register(0))
      assert 97 == value
    end

    test "load i0 from table with random" do
      source = """
      start:
        load tv, {a: 10, e: 1}
        load i0, 100
        load i1, 0 # counter for a's
        load i2, 0 # counter for e's

      next_char:
        eq i0, 0
        jmp_ok done

        load i3, tv
        eq i3, 'a'
        jmp_ok got_a
        eq i3, 'e'
        jmp_ok got_b

      got_a:
        inc i1
        dec i0
        jmp next_char

      got_b:
        inc i2
        dec i0
        jmp next_char

      done:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {a_count, _} = State.get_register(state, i_register(1))
      {e_count, _} = State.get_register(state, i_register(2))
      # 5x rather than 9x represents a safety margin since 100 might not
      # be enough to "average" out variations,  but it demonstrates that
      #  that a is appearing far more often than e as expected
      assert a_count > 5 * e_count
    end

    alias Mangle.FSMMatcher.FSM

    test "load match register" do
      source = """
      start:
        load m0, "bn"
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {matcher, _state} = State.get_register(state, m_register(0))
      assert match?(%FSM{}, matcher)
      assert match?([?b], Map.keys(matcher.transitions))
    end

    test "load match with multiple strings" do
      source = """
      start:
        load m0, "bd"
        load m0, "bn"
        load m0, "rz"
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {matcher, _state} = State.get_register(state, m_register(0))

      assert %Mangle.FSMMatcher.FSM{
               transitions: %{
                 ?b => %Mangle.FSMMatcher.FSM{
                   transitions: %{
                     ?d => %Mangle.FSMMatcher.FSM{transitions: %{}, accept?: true},
                     ?n => %Mangle.FSMMatcher.FSM{transitions: %{}, accept?: true}
                   },
                   accept?: false
                 },
                 ?r => %Mangle.FSMMatcher.FSM{
                   transitions: %{?z => %Mangle.FSMMatcher.FSM{transitions: %{}, accept?: true}},
                   accept?: false
                 }
               },
               accept?: false
             } == matcher
    end
  end

  describe "load into flag registers" do
    test "load f0, true" do
      source = """
      start:
        load f0, true
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, f_register(0))
      assert value == true
    end

    test "load f0, false" do
      source = """
      start:
        load f0, false
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, f_register(0))
      assert value == false
    end

    test "load f0, 1 coerces to true" do
      source = """
      start:
        load f0, 1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, f_register(0))
      assert value == true
    end

    test "load f0, 0 coerces to false" do
      source = """
      start:
        load f0, 0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, f_register(0))
      assert value == false
    end

    test "load f0, 42 coerces to true (any non-zero)" do
      source = """
      start:
        load f0, 42
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, f_register(0))
      assert value == true
    end

    test "load f0, i0 coerces register value" do
      source = """
      start:
        load i0, 5
        load f0, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, f_register(0))
      assert value == true
    end

    test "load f0, cf captures vm_flag" do
      source = """
      start:
        load w, in
        match w, 0, 't'
        load f0, cf
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "test")

      {value, _} = State.get_register(state, f_register(0))
      assert value == true
    end

    test "load f0, w.len coerces length to boolean" do
      source = """
      start:
        load w, "hello"
        load f0, w.len
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      {value, _} = State.get_register(state, f_register(0))
      assert value == true
    end
  end
end
