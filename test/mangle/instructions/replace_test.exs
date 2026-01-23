defmodule Mangle.Instructions.ReplaceTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.VM.Runner
  alias Mangle.Program

  describe "Test the replace instruction" do
    test "replace first char of w" do
      source = """
      start:
        load w, "hello"
        replace w, 0, 'c'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      ctx = Runner.run(program, "", [], %{init_registers: []})
      assert :ok = ctx.status

      state = ctx.state
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"cello" == str
    end

    test "replace last char of s0" do
      source = """
      start:
        load s0, "hello"
        replace s0, s0.li, 'e'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      ctx = Runner.run(program, "", [], %{init_registers: []})
      assert :ok = ctx.status

      state = ctx.state
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      assert ~c"helle" == str
    end

    test "replace with digraph from table inserts full digraph" do
      source = """
      start:
        load w, "cat"
        load ta, {sh: 1}
        replace w, 0, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      ctx = Runner.run(program, "", [], %{init_registers: []})
      assert :ok = ctx.status

      state = ctx.state
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      # "cat" with position 0 replaced by digraph "sh" becomes "shat" (word grows by 1)
      assert str == ~c"shat"
    end

    test "replace with trigraph from table inserts full trigraph" do
      source = """
      start:
        load w, "cat"
        load ta, {kth: 1}
        replace w, 0, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      ctx = Runner.run(program, "", [], %{init_registers: []})
      assert :ok = ctx.status

      state = ctx.state
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      # "cat" with position 0 replaced by trigraph "kth" becomes "kthat" (word grows by 2)
      assert str == ~c"kthat"
    end

    test "replace at end of word with digraph" do
      source = """
      start:
        load w, "cat"
        load ta, {sh: 1}
        replace w, w.li, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      ctx = Runner.run(program, "", [], %{init_registers: []})
      assert :ok = ctx.status

      state = ctx.state
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      # "cat" with position 2 (last char) replaced by digraph "sh" becomes "cash"
      assert str == ~c"cash"
    end

    test "replace at middle position with trigraph" do
      source = """
      start:
        load w, "hello"
        load ta, {xyz: 1}
        replace w, 2, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      ctx = Runner.run(program, "", [], %{init_registers: []})
      assert :ok = ctx.status

      state = ctx.state
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      # "hello" with position 2 ('l') replaced by trigraph "xyz" becomes "hexyzlo"
      assert str == ~c"hexyzlo"
    end

    test "replace in string register with digraph" do
      source = """
      start:
        load s0, "dog"
        load ta, {ch: 1}
        replace s0, 0, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      ctx = Runner.run(program, "", [], %{init_registers: []})
      assert :ok = ctx.status

      state = ctx.state
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      # "dog" with position 0 replaced by digraph "ch" becomes "chog"
      assert str == ~c"chog"
    end
  end
end
