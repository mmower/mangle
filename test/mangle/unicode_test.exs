defmodule Mangle.UnicodeTest do
  use ExUnit.Case

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner

  describe "Unicode integration" do
    test "insert Unicode character" do
      source = """
      start:
        load w, in
        insert w, 0, 'ñ'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "test")
      assert State.to_word(state) == "ñtest"
    end

    test "replace with Unicode" do
      source = """
      start:
        load w, in
        replace w, 0, 'á'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "test")
      assert State.to_word(state) == "áest"
    end

    test "process Unicode input word" do
      source = """
      start:
        load w, in
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "piñata")
      assert State.to_word(state) == "piñata"
    end

    test "frequency map with Unicode" do
      source = """
      start:
        load w, in
        load tv, {ñ:1, á:1, é:1}
        insert w, 0, tv
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      results =
        for _ <- 1..20 do
          %{status: :ok, state: state} = Runner.run(program, "test")
          word = State.to_word(state)
          String.first(word) in ["ñ", "á", "é"]
        end

      assert Enum.all?(results)
    end
  end

  describe "Unicode edge cases" do
    test "empty string" do
      state = State.from_word("") |> State.load_word_buffer()
      assert State.to_word(state) == ""
    end

    test "single Unicode char" do
      state = State.from_word("ñ") |> State.load_word_buffer()
      assert State.to_word(state) == "ñ"
    end

    test "all Unicode" do
      state = State.from_word("ñoño") |> State.load_word_buffer()
      assert State.to_word(state) == "ñoño"
    end

    test "mixed ASCII and Unicode" do
      state = State.from_word("piñata") |> State.load_word_buffer()
      assert state.chars == [?p, ?i, ?ñ, ?a, ?t, ?a]
      assert State.to_word(state) == "piñata"
    end
  end
end
