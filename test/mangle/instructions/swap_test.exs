defmodule Mangle.Instructions.SwapTest do
  use ExUnit.Case

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner

  describe "swap instruction" do
    test "swap w, 0, 1 swaps first two characters" do
      source = """
      start:
        load w, "hello"
        swap w, 0, 1
        halt
      """

      {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"ehllo" == str
    end

    test "swap w, 0, w.li swaps first and last characters" do
      source = """
      start:
        load w, "hello"
        swap w, 0, w.li
        halt
      """

      {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"oellh" == str
    end

    test "swap with same positions is a no-op" do
      source = """
      start:
        load w, "hello"
        swap w, 2, 2
        halt
      """

      {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"hello" == str
    end

    test "swap s0, 0, 1 swaps first two characters in string register" do
      source = """
      start:
        load s0, "world"
        swap s0, 0, 1
        halt
      """

      {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      assert ~c"owrld" == str
    end

    test "swap with register indices" do
      source = """
      start:
        load w, "abcde"
        load i0, 1
        load i1, 3
        swap w, i0, i1
        halt
      """

      {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")
      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"adcbe" == str
    end
  end
end
