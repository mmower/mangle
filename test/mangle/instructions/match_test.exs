defmodule Mangle.Instructions.MatchTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.Instructions.Match
  alias Mangle.FSMMatcher
  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.Program
  alias Mangle.VM.Runner
  import Mangle.ProgHelper

  describe "Test the match instruction" do
    test "fail to match a single character" do
      source = """
      start:
        load w, "hello"
        match w, 0, 'w'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Unsuccessful match should clear the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == false
    end

    test "match a single character" do
      source = """
      start:
        load w, "hello"
        match w, 0, 'h'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == true
    end

    test "match a single character code" do
      source = """
      start:
        load w, "able"
        match w, 0, 97
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == true
    end

    test "match a single register" do
      source = """
      start:
        load w, "able"
        load i0, 97
        match w, 0, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == true
    end

    test "match a table char" do
      source = """
      start:
        load w, "alpha"
        load ta, "a"
        match w, 0, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == true
    end

    test "fail to match a table char" do
      source = """
      start:
        load w, "alpha"
        load ta, "b"
        match w, 0, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == false
    end

    test "match multiple characters" do
      source = """
      start:
        load w, "alpha"
        match w, 0, 'a', 'l', 'p'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == true
    end

    test "match multiple characters with difference sources" do
      source = """
      start:
        load w, "alpha"
        load i0, 108
        load ta, "pha"
        match w, 0, 97, i0, ta, ta, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == true
    end

    test "match using an FSM matcher" do
      source = """
      start:
        load w, "bright"
        load m0, "bi"
        load m0, "br"

        match w, 0, m0, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == true
      assert {2, _state} = State.get_register(state, i_register(0))
    end

    test "no match using an FSM matcher" do
      source = """
      start:
        load w, "bright"
        load m0, "bn"
        load m0, "bf"

        match w, 0, m0, i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: state} = Runner.run(program, "")

      # Successful match should set the vm_flag
      assert is_nil(state.error)
      assert state.vm_flag == false
      assert {0, _state} = State.get_register(state, i_register(0))
    end

    def strings do
      [
        ~c"bn",
        ~c"bp",
        ~c"bt",
        ~c"bk",
        ~c"bd",
        ~c"bg",
        ~c"bm",
        ~c"dl",
        ~c"dn",
        ~c"dm",
        ~c"dg",
        ~c"dt",
        ~c"dv",
        ~c"fp",
        ~c"fb",
        ~c"fk",
        ~c"fg",
        ~c"fv",
        ~c"fn",
        ~c"fm",
        ~c"fs",
        ~c"ft",
        ~c"gd",
        ~c"gb",
        ~c"gp",
        ~c"gk",
        ~c"gm",
        ~c"gn",
        ~c"gv",
        ~c"hm",
        ~c"hn",
        ~c"hl",
        ~c"hr",
        ~c"hp",
        ~c"hb",
        ~c"jk",
        ~c"jp",
        ~c"jb",
        ~c"jd",
        ~c"jt",
        ~c"kg",
        ~c"kp",
        ~c"kb",
        ~c"kd",
        ~c"kt",
        ~c"kv",
        ~c"lm",
        ~c"ln",
        ~c"lp",
        ~c"lb",
        ~c"ld",
        ~c"lv",
        ~c"mg",
        ~c"md",
        ~c"mb",
        ~c"mf",
        ~c"mk",
        ~c"mn",
        ~c"mv",
        ~c"ngl",
        ~c"ngr",
        ~c"nl",
        ~c"nr",
        ~c"np",
        ~c"nb",
        ~c"ntb",
        ~c"ntg",
        ~c"pf",
        ~c"pn",
        ~c"pt",
        ~c"pb",
        ~c"psb",
        ~c"psd",
        ~c"psg",
        ~c"rg",
        ~c"rb",
        ~c"rdg",
        ~c"rfp",
        ~c"rk",
        ~c"rmk",
        ~c"sb",
        ~c"sd",
        ~c"sf",
        ~c"sg",
        ~c"sv",
        ~c"tl",
        ~c"tm",
        ~c"tn",
        ~c"tv",
        ~c"vl",
        ~c"vn",
        ~c"vr",
        ~c"zb",
        ~c"zd",
        ~c"zg",
        ~c"zv"
      ]
    end

    def matcher do
      Enum.reduce(strings(), %FSMMatcher.FSM{}, fn string, fsm ->
        FSMMatcher.insert(fsm, string)
      end)
    end

    test "no match for udacioten" do
      matcher = matcher()
      state = State.from_word("udacioten") |> State.load_word_buffer()
      state = State.put_register(state, m_register(0), matcher)
      state = Match.execute(state, [w_register(), {:integer, 0}, m_register(0), i_register(0)])

      assert nil == state.error
      assert false == state.vm_flag
    end
  end
end
