defmodule Mangle.Instructions.InsertTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner
  import Mangle.ProgHelper

  describe "Test the insert instruction" do
    test "insert char into w" do
      source = """
      start:
        load w, "hllo"
        insert w, 1, 'e'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program)
      assert nil == state.error

      {str, _} = State.get_register(state, w_register())
      assert ~c"hello" == str
    end

    test "insert char into s0" do
      source = """
      start:
        load s0, "hllo"
        insert s0, 1, 'a'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program)
      assert nil == state.error

      {str, _} = State.get_register(state, s_register(0))
      assert ~c"hallo" == str
    end

    test "insert char into s0 from i0" do
      source = """
      start:
        load s0, "hllo"
        load i0, 97
        insert s0, 1, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program)
      assert nil == state.error

      {str, _} = State.get_register(state, s_register(0))
      assert ~c"hallo" == str
    end

    test "insert str into s0" do
      source = """
      start:
        load s0, "abc"
        insert s0, s0.len, "de"
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program)
      assert nil == state.error

      {str, _} = State.get_register(state, s_register(0))
      assert ~c"abcde" == str
    end

    test "insert s1 into s0" do
      source = """
      start:
        load s0, "abc"
        load s1, "de"
        insert s0, s0.len, s1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program)
      assert nil == state.error

      {str, _} = State.get_register(state, s_register(0))
      assert ~c"abcde" == str
    end
  end

  test "insert from table with digraph" do
    source = """
    start:
      load ta, {sh: 1}
      insert w, 0, ta
      halt
    """

    assert {:ok, %Program{} = program} = Parser.parse(source)
    %{status: :ok, state: state} = Runner.run(program)
    assert nil == state.error

    {str, _} = State.get_register(state, w_register())
    assert ~c"sh" == str
  end

  test "insert from table with trigraph" do
    source = """
    start:
      load ta, {kth: 1}
      insert w, 0, ta
      halt
    """

    assert {:ok, %Program{} = program} = Parser.parse(source)
    %{status: :ok, state: state} = Runner.run(program)
    assert nil == state.error

    {str, _} = State.get_register(state, w_register())
    assert ~c"kth" == str
  end

  test "insert trigraph at middle position" do
    source = """
    start:
      load w, "plan"
      load ta, {kth: 1}
      insert w, 2, ta
      halt
    """

    assert {:ok, %Program{} = program} = Parser.parse(source)
    %{status: :ok, state: state} = Runner.run(program)
    assert nil == state.error

    {str, _} = State.get_register(state, w_register())
    assert ~c"plktha" ++ ~c"n" == str
  end

  test "insert trigraph at end position" do
    source = """
    start:
      load w, "plan"
      load ta, {kth: 1}
      insert w, w.len, ta
      halt
    """

    assert {:ok, %Program{} = program} = Parser.parse(source)
    %{status: :ok, state: state} = Runner.run(program)
    assert nil == state.error

    {str, _} = State.get_register(state, w_register())
    assert ~c"plankth" == str
  end

  test "insert mixed graphemes - single, digraph, trigraph" do
    source = """
    start:
      load ta, {a: 1}
      load tb, {sh: 1}
      load tc, {kth: 1}
      insert w, 0, ta
      insert w, 1, tb
      insert w, 3, tc
      halt
    """

    assert {:ok, %Program{} = program} = Parser.parse(source)
    %{status: :ok, state: state} = Runner.run(program)
    assert nil == state.error

    {str, _} = State.get_register(state, w_register())
    # Expected: a (1 char) + sh (2 chars) + kth (3 chars) = "ashkth"
    assert ~c"ashkth" == str
  end
end
