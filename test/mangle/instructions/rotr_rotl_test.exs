defmodule Mangle.RotrRotlTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner

  describe "Test rotl instruction" do
    test "rotl w=hello -> elloh" do
      source = """
      start:
        load w, "hello"
        rotl w
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"elloh" == str
    end

    test "rotl w=hello, 2 -> llohe" do
      source = """
      start:
        load w, "hello"
        rotl w, 2
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"llohe" == str
    end

    test "rotl s0=hello, 1 -> elloh" do
      source = """
      start:
        load s0, "hello"
        rotl s0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      assert ~c"elloh" == str
    end

    test "rotl s0=hello, 3 -> lohel" do
      source = """
      start:
        load s0, "hello"
        rotl s0, 3
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      assert ~c"lohel" == str
    end
  end

  describe "Test the rotr instruction" do
    test "rotr w=hello, 1 => ohell" do
      source = """
      start:
        load w, "hello"
        rotr w
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"ohell" == str
    end

    test "rotr w=hello, 2" do
      source = """
      start:
        load w, "hello"
        rotr w, 2
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, :word})
      assert ~c"lohel" == str
    end

    test "rotr s0=hello, 1" do
      source = """
      start:
        load s0, "hello"
        rotr s0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      assert ~c"ohell" == str
    end

    test "rotr s0=hello, 3 => llohe" do
      source = """
      start:
        load s0, "hello"
        rotr s0, 3
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {str, _} = State.get_register(state, {:register, :string, 0})
      assert ~c"llohe" == str
    end
  end
end
