defmodule Mangle.CharTableTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.CharTable

  describe "from_string/1" do
    test "creates table from string with equal weights" do
      assert {:ok, table} = CharTable.from_string("aeiou")
      assert table.chars == [?a, ?e, ?i, ?o, ?u]
      assert table.weights == [1.0, 1.0, 1.0, 1.0, 1.0]
    end

    test "builds cumulative distribution for equal weights" do
      {:ok, table} = CharTable.from_string("aeiou")
      # Equal weights -> cumulative should be [0.2, 0.4, 0.6, 0.8, 1.0]
      assert length(table.cumulative) == 5
      assert_in_delta List.last(table.cumulative), 1.0, 0.0001
    end

    test "handles single character" do
      assert {:ok, table} = CharTable.from_string("x")
      assert table.chars == [?x]
      assert table.weights == [1.0]
      assert table.cumulative == [1.0]
    end

    test "empty string returns error" do
      assert {:error, _reason} = CharTable.from_string("")
    end

    property "all chars from string are in table" do
      forall s <- non_empty(list(integer(?a, ?z))) do
        str = List.to_string(s)
        {:ok, table} = CharTable.from_string(str)
        table.chars == s
      end
    end
  end

  describe "from_frequencies/1" do
    test "creates table from frequency map" do
      freq = %{?a => 2.0, ?e => 4.0, ?i => 2.0, ?o => 2.0}
      assert {:ok, table} = CharTable.from_frequencies(freq)
      assert Enum.sort(table.chars) == [?a, ?e, ?i, ?o]
    end

    test "normalizes weights correctly" do
      # Total weight = 10.0, so normalized: a=0.2, e=0.4, i=0.2, o=0.2
      freq = %{?a => 2.0, ?e => 4.0, ?i => 2.0, ?o => 2.0}
      {:ok, table} = CharTable.from_frequencies(freq)

      total = Enum.sum(table.weights)
      assert_in_delta total, 1.0, 0.0001
    end

    test "builds cumulative distribution" do
      freq = %{?a => 1.0, ?b => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert List.last(table.cumulative) == 1.0
    end

    test "handles integer weights" do
      freq = %{?a => 1, ?b => 2, ?c => 3}
      assert {:ok, table} = CharTable.from_frequencies(freq)
      assert length(table.chars) == 3
    end

    test "empty map returns error" do
      assert {:error, reason} = CharTable.from_frequencies(%{})
      assert is_binary(reason)
    end

    test "zero weight characters are excluded" do
      freq = %{?a => 1.0, ?b => 0.0, ?c => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      refute ?b in table.chars
      assert ?a in table.chars
      assert ?c in table.chars
    end

    test "all zero weights returns error" do
      freq = %{?a => 0.0, ?b => 0.0}
      assert {:error, _reason} = CharTable.from_frequencies(freq)
    end

    test "accepts digraph tuples as keys" do
      freq = %{{?s, ?h} => 2.0, ?a => 1.0}
      assert {:ok, table} = CharTable.from_frequencies(freq)
      assert {?s, ?h} in table.chars
      assert ?a in table.chars
    end

    test "mixed single chars and digraphs" do
      freq = %{?b => 1, ?c => 1, {?s, ?h} => 2, {?t, ?h} => 1}
      assert {:ok, table} = CharTable.from_frequencies(freq)
      assert length(table.chars) == 4
      assert ?b in table.chars
      assert {?s, ?h} in table.chars
      assert {?t, ?h} in table.chars
    end

    test "accepts trigraph tuples as keys" do
      freq = %{{?k, ?t, ?h} => 2.0, ?a => 1.0}
      assert {:ok, table} = CharTable.from_frequencies(freq)
      assert {?k, ?t, ?h} in table.chars
      assert ?a in table.chars
    end

    test "mixed single chars, digraphs, and trigraphs" do
      freq = %{?a => 1, {?s, ?h} => 2, {?k, ?t, ?h} => 3, {?c, ?h} => 1}
      assert {:ok, table} = CharTable.from_frequencies(freq)
      assert length(table.chars) == 4
      assert ?a in table.chars
      assert {?s, ?h} in table.chars
      assert {?k, ?t, ?h} in table.chars
      assert {?c, ?h} in table.chars
    end
  end

  describe "select_random/2" do
    test "returns char and updated rand_state" do
      {:ok, table} = CharTable.from_string("aeiou")
      rand_state = :rand.seed_s(:exsss, {42, 42, 42})

      {char, new_rand_state} = CharTable.select_random(table, rand_state)

      assert is_integer(char)
      assert char in table.chars
      assert new_rand_state != rand_state
    end

    test "same seed produces same sequence" do
      {:ok, table} = CharTable.from_string("aeiou")
      rand_state1 = :rand.seed_s(:exsss, {42, 42, 42})
      rand_state2 = :rand.seed_s(:exsss, {42, 42, 42})

      {char1, state1} = CharTable.select_random(table, rand_state1)
      {char2, state2} = CharTable.select_random(table, rand_state2)

      assert char1 == char2

      {char1b, _} = CharTable.select_random(table, state1)
      {char2b, _} = CharTable.select_random(table, state2)

      assert char1b == char2b
    end

    property "returned char is always in table" do
      forall {chars, seed} <- {non_empty(list(integer(?a, ?z))), pos_integer()} do
        str = List.to_string(Enum.uniq(chars))

        case CharTable.from_string(str) do
          {:ok, table} ->
            rand_state = :rand.seed_s(:exsss, {seed, seed, seed})
            {char, _} = CharTable.select_random(table, rand_state)
            char in table.chars

          {:error, _} ->
            # Empty after dedup - skip
            true
        end
      end
    end

    test "can select digraphs from table" do
      freq = %{{?s, ?h} => 1}
      {:ok, table} = CharTable.from_frequencies(freq)
      rand_state = :rand.seed_s(:exsss, {42, 42, 42})

      {selected, _} = CharTable.select_random(table, rand_state)
      assert selected == {?s, ?h}
    end

    test "can select mixed chars and digraphs" do
      freq = %{?a => 1, {?s, ?h} => 1}
      {:ok, table} = CharTable.from_frequencies(freq)
      rand_state = :rand.seed_s(:exsss, {42, 42, 42})

      {selected, _} = CharTable.select_random(table, rand_state)
      assert selected in [?a, {?s, ?h}]
    end

    test "can select trigraphs from table" do
      freq = %{{?k, ?t, ?h} => 1}
      {:ok, table} = CharTable.from_frequencies(freq)
      rand_state = :rand.seed_s(:exsss, {42, 42, 42})

      {selected, _} = CharTable.select_random(table, rand_state)
      assert selected == {?k, ?t, ?h}
    end

    test "can select mixed chars, digraphs, and trigraphs" do
      freq = %{?a => 1, {?s, ?h} => 1, {?k, ?t, ?h} => 1}
      {:ok, table} = CharTable.from_frequencies(freq)
      rand_state = :rand.seed_s(:exsss, {42, 42, 42})

      {selected, _} = CharTable.select_random(table, rand_state)
      assert selected in [?a, {?s, ?h}, {?k, ?t, ?h}]
    end
  end

  describe "member?/2" do
    test "returns true for character in table" do
      {:ok, table} = CharTable.from_string("aeiou")
      assert CharTable.member?(table, ?a)
      assert CharTable.member?(table, ?e)
      assert CharTable.member?(table, ?i)
      assert CharTable.member?(table, ?o)
      assert CharTable.member?(table, ?u)
    end

    test "returns false for character not in table" do
      {:ok, table} = CharTable.from_string("aeiou")
      refute CharTable.member?(table, ?b)
      refute CharTable.member?(table, ?c)
      refute CharTable.member?(table, ?z)
    end

    test "works with frequency-based tables" do
      freq = %{?a => 2.0, ?e => 4.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.member?(table, ?a)
      assert CharTable.member?(table, ?e)
      refute CharTable.member?(table, ?i)
    end

    test "returns true for digraph in table" do
      freq = %{{?s, ?h} => 1, ?a => 1}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.member?(table, {?s, ?h})
      assert CharTable.member?(table, ?a)
    end

    test "returns false for digraph not in table" do
      freq = %{{?s, ?h} => 1}
      {:ok, table} = CharTable.from_frequencies(freq)
      refute CharTable.member?(table, {?t, ?h})
      refute CharTable.member?(table, ?s)
    end

    property "member? returns true iff char is in table.chars" do
      forall {chars, test_char} <- {non_empty(list(integer(?a, ?z))), integer(?a, ?z)} do
        str = List.to_string(Enum.uniq(chars))

        case CharTable.from_string(str) do
          {:ok, table} ->
            CharTable.member?(table, test_char) == test_char in table.chars

          {:error, _} ->
            true
        end
      end
    end
  end

  describe "match_char/2" do
    test "matches single char in table" do
      {:ok, table} = CharTable.from_string("aeiou")
      assert CharTable.match_char(table, ?a)
      assert CharTable.match_char(table, ?e)
      assert CharTable.match_char(table, ?u)
    end

    test "returns false for char not in table" do
      {:ok, table} = CharTable.from_string("aeiou")
      refute CharTable.match_char(table, ?b)
      refute CharTable.match_char(table, ?x)
    end

    test "matches first char of digraph" do
      freq = %{{?s, ?h} => 1.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?s)
    end

    test "matches second char of digraph" do
      freq = %{{?s, ?h} => 1.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?h)
    end

    test "matches single char alongside digraph" do
      freq = %{{?s, ?h} => 1.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?a)
    end

    test "returns false for char not in table with digraphs" do
      freq = %{{?s, ?h} => 1.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      refute CharTable.match_char(table, ?b)
      refute CharTable.match_char(table, ?x)
    end

    test "handles table with only digraphs" do
      freq = %{{?s, ?h} => 1.0, {?t, ?h} => 1.0, {?c, ?h} => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?s)
      assert CharTable.match_char(table, ?h)
      assert CharTable.match_char(table, ?t)
      assert CharTable.match_char(table, ?c)
      refute CharTable.match_char(table, ?a)
    end

    test "matches first char of trigraph" do
      freq = %{{?k, ?t, ?h} => 1.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?k)
    end

    test "matches second char of trigraph" do
      freq = %{{?k, ?t, ?h} => 1.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?t)
    end

    test "matches third char of trigraph" do
      freq = %{{?k, ?t, ?h} => 1.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?h)
    end

    test "matches single char alongside trigraph" do
      freq = %{{?k, ?t, ?h} => 1.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?a)
    end

    test "handles table with mixed digraphs and trigraphs" do
      freq = %{{?s, ?h} => 1.0, {?k, ?t, ?h} => 1.0, {?c, ?h} => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      assert CharTable.match_char(table, ?s)
      assert CharTable.match_char(table, ?h)
      assert CharTable.match_char(table, ?k)
      assert CharTable.match_char(table, ?t)
      assert CharTable.match_char(table, ?c)
      refute CharTable.match_char(table, ?a)
    end
  end

  describe "format/1" do
    test "formats single characters with percentages" do
      freq = %{?a => 1.0, ?b => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      result = CharTable.format(table)
      # Format uses 1 decimal place and pads grapheme to 3 chars, percentage to 5 chars
      assert result =~ "a:  50.0%"
      assert result =~ "b:  50.0%"
    end

    test "formats digraphs as two-char strings" do
      freq = %{{?s, ?h} => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      result = CharTable.format(table)
      assert result =~ "sh: 100.0%"
    end

    test "formats trigraphs as three-char strings" do
      freq = %{{?k, ?t, ?h} => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      result = CharTable.format(table)
      assert result =~ "kth: 100.0%"
    end

    test "formats mixed graphemes" do
      freq = %{?a => 2.0, {?s, ?h} => 1.0, {?k, ?t, ?h} => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      result = CharTable.format(table)
      assert result =~ "a:  50.0%"
      assert result =~ "sh:  25.0%"
      assert result =~ "kth:  25.0%"
    end

    test "formats each entry on its own line" do
      freq = %{?a => 1.0, ?b => 1.0, ?c => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      result = CharTable.format(table)
      lines = String.split(result, "\n", trim: true)
      assert length(lines) == 3
    end

    test "handles unicode characters" do
      freq = %{?ñ => 1.0, ?á => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)
      result = CharTable.format(table)
      assert result =~ "á:  50.0%"
      assert result =~ "ñ:  50.0%"
    end
  end

  describe "weighted selection distribution" do
    test "heavily weighted character is selected more often" do
      # e has 9x weight of a
      freq = %{?e => 9.0, ?a => 1.0}
      {:ok, table} = CharTable.from_frequencies(freq)

      # Run 1000 selections
      rand_state = :rand.seed_s(:exsss, {12345, 12345, 12345})

      {counts, _final_state} =
        Enum.reduce(1..1000, {%{}, rand_state}, fn _, {acc, state} ->
          {char, new_state} = CharTable.select_random(table, state)
          {Map.update(acc, char, 1, &(&1 + 1)), new_state}
        end)

      e_count = Map.get(counts, ?e, 0)
      a_count = Map.get(counts, ?a, 0)

      # e should be selected roughly 9x more often
      # With 1000 samples, e should be ~900, a should be ~100
      # Allow reasonable variance
      assert e_count > a_count * 3, "e_count=#{e_count}, a_count=#{a_count}"
    end
  end
end
