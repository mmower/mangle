defmodule Mangle.FSMMatcherTest do
  use ExUnit.Case

  alias Mangle.FSMMatcher
  alias Mangle.FSMMatcher.FSM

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
    Enum.reduce(strings(), %FSM{}, fn string, fsm -> FSMMatcher.insert(fsm, string) end)
  end

  describe "Build FSMatcher" do
    test "builds from string list" do
      matcher = matcher()
      assert match?(%FSM{}, matcher)

      assert [?b, ?d, ?f, ?g, ?h, ?j, ?k, ?l, ?m, ?n, ?p, ?r, ?s, ?t, ?v, ?z] =
               Map.keys(matcher.transitions)
    end

    test "no match: q" do
      matcher = matcher()
      assert :dead = FSMMatcher.step(matcher, ?q)
    end

    test "matches: bn" do
      matcher = matcher()
      {:ok, matcher} = FSMMatcher.step(matcher, ?b)
      {:ok, matcher} = FSMMatcher.step(matcher, ?n)

      assert true == FSMMatcher.accept?(matcher)
    end

    test "matches: dg" do
      matcher = matcher()
      {:ok, matcher} = FSMMatcher.step(matcher, ?d)
      {:ok, matcher} = FSMMatcher.step(matcher, ?g)

      assert true == FSMMatcher.accept?(matcher)
    end

    test "no match: bu" do
      matcher = matcher()
      {:ok, matcher} = FSMMatcher.step(matcher, ?b)
      assert :dead = FSMMatcher.step(matcher, ?u)
    end
  end

  describe "collect_patterns/1" do
    test "returns empty list for empty FSM" do
      fsm = %FSM{}
      assert [] = FSMMatcher.collect_patterns(fsm)
    end

    test "returns single pattern" do
      fsm = %FSM{} |> FSMMatcher.insert(~c"ab")
      assert ["ab"] = FSMMatcher.collect_patterns(fsm)
    end

    test "returns multiple patterns" do
      fsm =
        %FSM{}
        |> FSMMatcher.insert(~c"ab")
        |> FSMMatcher.insert(~c"cd")

      patterns = FSMMatcher.collect_patterns(fsm)
      assert Enum.sort(patterns) == ["ab", "cd"]
    end

    test "returns patterns with shared prefixes" do
      fsm =
        %FSM{}
        |> FSMMatcher.insert(~c"bn")
        |> FSMMatcher.insert(~c"bp")
        |> FSMMatcher.insert(~c"bg")

      patterns = FSMMatcher.collect_patterns(fsm)
      assert Enum.sort(patterns) == ["bg", "bn", "bp"]
    end

    test "returns patterns of varying lengths" do
      fsm =
        %FSM{}
        |> FSMMatcher.insert(~c"a")
        |> FSMMatcher.insert(~c"ab")
        |> FSMMatcher.insert(~c"abc")

      patterns = FSMMatcher.collect_patterns(fsm)
      assert Enum.sort(patterns) == ["a", "ab", "abc"]
    end
  end

  describe "String.Chars implementation" do
    test "empty FSM" do
      fsm = %FSM{}
      assert "FSM(empty)" = to_string(fsm)
    end

    test "FSM with patterns" do
      fsm =
        %FSM{}
        |> FSMMatcher.insert(~c"bn")
        |> FSMMatcher.insert(~c"bp")

      result = to_string(fsm)
      assert result =~ "FSM("
      assert result =~ "bn"
      assert result =~ "bp"
    end
  end
end
