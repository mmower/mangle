defmodule Mangle.ParserTest do
  use ExUnit.Case
  use PropCheck

  alias Ergo.Context

  alias Mangle.VM.State
  alias Mangle.Parser
  alias Mangle.VM.Runner
  alias Mangle.Program
  import Mangle.ProgHelper

  defp assert_parses(parser, source, expected_ast) do
    assert %Context{status: :ok, ast: ^expected_ast} = Ergo.parse(parser, source)
  end

  defp assert_wont_parse(parser, source) do
    assert %Context{status: {code, _}} = Ergo.parse(parser, source)
    assert code in [:error, :fatal]
  end

  def assert_program(program, example) do
    assert example == Tuple.to_list(program.instructions)
  end

  def program_list(program), do: Tuple.to_list(program.instructions)

  import Mangle.Guards

  describe "Unicode char literals" do
    test "parses Latin-1" do
      assert_parses(Parser.char_literal(), "'ñ'", {:char, ?ñ})
      assert_parses(Parser.char_literal(), "'á'", {:char, ?á})
    end

    test "full program with Unicode char" do
      source = """
      start:
        load i0, 'ñ'
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program)
      {value, _} = State.get_register(result, i_register(0))
      assert value == ?ñ
    end
  end

  describe "Unicode frequency maps" do
    test "parses single Unicode chars" do
      assert_parses(
        Parser.frequency_map(),
        "{ñ:1, á:2}",
        {:freq_map, %{225 => 2.0, 241 => 1.0}}
      )
    end

    test "parses digraphs with Unicode" do
      assert_parses(
        Parser.frequency_map(),
        "{añ:1, eá:2}",
        {:freq_map, %{{97, 241} => 1.0, {101, 225} => 2.0}}
      )
    end

    test "full program with Unicode freq map" do
      source = """
      start:
        load tv, {ñ:1, á:1}
        load r, 42
        load i0, tv
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program)
      {value, _} = State.get_register(result, i_register(0))
      assert value in [?ñ, ?á]
    end
  end

  describe "guards" do
    test "is_string_value" do
      assert match?(term when is_string_value(term), s_value("foo"))
    end

    test "is_char_value" do
      assert match?(term when is_char_value(term), c_value(?x))
    end

    test "is_numeric_value" do
      assert match?(term when is_numeric_value(term), i_value(1))
    end

    test "is_register" do
      assert match?(term when is_register(term), w_register())
      assert match?(term when is_register(term), i_register(0))
      assert match?(term when is_register(term), c_register())
      assert match?(term when is_register(term), r_register())
      assert match?(term when is_register(term), s_register(1))
      assert match?(term when is_register(term), t_register(:v))
      refute match?(term when is_register(term), i_value(0))
    end

    test "is_general_register" do
      assert match?(term when is_general_register(term), i_register(0))
      assert match?(term when is_general_register(term), s_register(0))
      assert match?(term when is_general_register(term), f_register(0))
    end

    test "is_index_register" do
      assert match?(term when is_index_register(term), i_register(0))
      assert match?(term when is_index_register(term), c_register())
      refute match?(term when is_index_register(term), s_register(0))
      refute match?(term when is_index_register(term), f_register(0))
    end

    test "is_string_register" do
      assert match?(term when is_string_register(term), s_register(0))
      assert match?(term when is_string_register(term), w_register())
      assert match?(term when is_string_register(term), in_register())
      refute match?(term when is_string_register(term), i_register(0))
      refute match?(term when is_string_register(term), f_register(0))
    end

    test "is_word_register" do
      assert match?(term when is_word_register(term), w_register())
      refute match?(term when is_word_register(term), s_register(0))
      refute match?(term when is_word_register(term), i_register(1))
    end

    test "is_in_register" do
      assert match?(term when is_in_register(term), in_register())
      refute match?(term when is_in_register(term), s_register(0))
      refute match?(term when is_in_register(term), w_register())
      refute match?(term when is_in_register(term), i_register(1))
    end

    test "is_table_register" do
      assert match?(term when is_table_register(term), t_register(:v))
      refute match?(term when is_table_register(term), s_register(0))
      refute match?(term when is_table_register(term), i_register(0))
      refute match?(term when is_table_register(term), f_register(0))
    end

    test "is_string_source" do
      assert match?(term when is_string_source(term), w_register())
      assert match?(term when is_string_source(term), in_register())
      assert match?(term when is_string_source(term), s_register(0))
      refute match?(term when is_string_source(term), i_register(0))
      refute match?(term when is_string_source(term), f_register(0))
      refute match?(term when is_string_source(term), t_register(:v))
    end

    test "is_char_source" do
      assert match?(term when is_char_source(term), i_register(0))
      assert match?(term when is_char_source(term), c_value(?x))
      assert match?(term when is_char_source(term), t_register(:v))
      refute match?(term when is_char_source(term), s_register(0))
      refute match?(term when is_char_source(term), f_register(0))
    end

    test "is_string_target" do
      assert match?(term when is_string_target(term), w_register())
      assert match?(term when is_string_target(term), s_register(0))
      refute match?(term when is_string_target(term), i_register(0))
      refute match?(term when is_string_target(term), f_register(0))
      refute match?(term when is_string_target(term), t_register(:v))
    end

    test "is_index_prop" do
      assert match?(term when is_index_prop(term), len_prop(w_register()))
      assert match?(term when is_index_prop(term), li_prop(s_register(0)))
    end

    test "is_index_value" do
      assert match?(term when is_index_value(term), i_register(0))
      # Because of Elixir type system limitations we need to use a helper function
      # that uses the guard, rather than matching the guard directly
      assert index_value?(i_value(0))
      assert match?(term when is_index_prop(term), li_prop(s_register(0)))
    end

    test "is_freq_map" do
      assert match?(term when is_freq_map(term), {:freq_map, %{}})
    end

    test "is_flag_register" do
      assert match?(term when is_flag_register(term), f_register(0))
      refute match?(term when is_flag_register(term), i_register(0))
      refute match?(term when is_flag_register(term), s_register(0))
    end
  end

  describe "utility parsers" do
    test "parse digits to numeric indexes" do
      assert_parses(Parser.numeric_index(), "0", 0)
    end

    test "parse characters to char indexes" do
      assert_parses(Parser.char_index(?a), "a", :a)
    end

    test "rejects invalid register suffixes" do
      assert_wont_parse(Parser.index_register(), "i!")
      assert_wont_parse(Parser.index_register(), "ia")
    end

    test "parses cursor register" do
      assert_parses(Parser.cursor_register(), "c", c_register())
    end

    test "parses numeric_register spec" do
      for i <- 0..9, do: assert_parses(Parser.index_register(), "i#{i}", i_register(i))
    end

    test "parses label definition" do
      assert_parses(Parser.label_def(), "start:", "start")
    end

    test "parses string literal" do
      assert_parses(Parser.string_literal(), "\"foo\"", s_value("foo"))
    end

    test "parses char literal" do
      assert_parses(Parser.char_literal(), "'a'", c_value(?a))
    end

    test "parses char literal with hyphen" do
      assert_parses(Parser.char_literal(), "'-'", c_value(?-))
    end

    test "parses escaped apostrophe in char literal" do
      assert_parses(Parser.char_literal(), "'\\''", c_value(?'))
    end

    test "parses freq_entry" do
      assert_parses(Parser.freq_entry(), "a: 1.0", {?a, 1.0})
      assert_parses(Parser.freq_entry(), "as: 2", {{?a, ?s}, 2.0})
      assert_parses(Parser.freq_entry(), "kth: 3", {{?k, ?t, ?h}, 3.0})
    end

    test "parses freq_entry with hyphen" do
      assert_parses(Parser.freq_entry(), "-: 1.0", {?-, 1.0})
      assert_parses(Parser.freq_entry(), "a-: 2", {{?a, ?-}, 2.0})
      assert_parses(Parser.freq_entry(), "-a: 3", {{?-, ?a}, 3.0})
    end

    test "parses freq_entry with apostrophe" do
      assert_parses(Parser.freq_entry(), "': 1.0", {?', 1.0})
      assert_parses(Parser.freq_entry(), "a': 2", {{?a, ?'}, 2.0})
      assert_parses(Parser.freq_entry(), "'a: 3", {{?', ?a}, 3.0})
    end

    test "freq_entry rejects 4+ character sequences" do
      result = Ergo.parse(Parser.freq_entry(), "abcd: 1.0")
      assert %Context{status: {status, _errors}} = result
      assert status in [:error, :fatal]
    end

    test "freq_entry with missing value gives clear error" do
      result = Ergo.parse(Parser.freq_entry(), "n:")
      assert %Context{status: {status, errors}} = result
      assert status in [:error, :fatal]
      # Should have a clear error message about missing numeric value
      error_str = inspect(errors)
      assert error_str =~ "Missing numeric value" or error_str =~ "expected number"
    end

    test "parses frequency_map" do
      assert_parses(Parser.frequency_map(), "{a: 1, b: 2}", {:freq_map, %{?a => 1.0, ?b => 2.0}})
    end

    test "parses wildcard" do
      assert_parses(Parser.wildcard(), "?", :wildcard)
    end

    test "parses numeric_index" do
      for i <- 0..9, do: assert_parses(Parser.numeric_index(), "#{i}", i)
    end

    test "parses char_index" do
      for i <- ?a..?z,
          do:
            assert_parses(
              Parser.char_index(i),
              List.to_string([i]),
              List.to_string([i]) |> String.to_atom()
            )
    end

    test "parses string_register" do
      for i <- 0..9, do: assert_parses(Parser.string_register(), "s#{i}", s_register(i))
    end

    test "parses flag_register" do
      for i <- 0..9, do: assert_parses(Parser.flag_register(), "f#{i}", f_register(i))
    end

    test "parses match_register" do
      for i <- 0..9, do: assert_parses(Parser.match_register(), "m#{i}", m_register(i))
    end

    test "parses indexed_register" do
      assert_parses(Parser.indexed_register(), "i0", i_register(0))
      assert_parses(Parser.indexed_register(), "s4", s_register(4))
      assert_parses(Parser.indexed_register(), "f9", f_register(9))
    end

    test "parses word_register" do
      assert_parses(Parser.word_register(), "w", w_register())
    end

    test "parses in_register" do
      assert_parses(Parser.in_register(), "in", in_register())
    end

    test "parses named_register" do
      assert_parses(Parser.named_register(), "w", w_register())
      assert_parses(Parser.named_register(), "in", in_register())
    end

    test "parses table_register" do
      assert_parses(Parser.table_register(), "ta", t_register(:a))
    end

    test "parses register" do
      assert_parses(Parser.register(), "i0", i_register(0))
      assert_parses(Parser.register(), "s4", s_register(4))
      assert_parses(Parser.register(), "tv", t_register(:v))
      assert_parses(Parser.register(), "w", w_register())
    end

    test "parses register property" do
      assert_parses(Parser.register_property(), ".len", {:prop, :len})
      assert_parses(Parser.register_property(), ".li", {:prop, :li})
    end

    test "parses register_access" do
      assert_parses(Parser.register_access(), "s0.len", len_prop(s_register(0)))
      assert_parses(Parser.register_access(), "w.li", li_prop(w_register()))
    end

    test "parses integer_value" do
      assert_parses(Parser.integer_value(), "42", i_value(42))
    end

    test "parses argument" do
      assert_parses(Parser.argument(), "'a'", {:char, ?a})
      assert_parses(Parser.argument(), "\"foo\"", s_value("foo"))
      assert_parses(Parser.argument(), "42", i_value(42))
      assert_parses(Parser.argument(), "s0.len", len_prop(s_register(0)))
      assert_parses(Parser.argument(), "?", :wildcard)
      assert_parses(Parser.argument(), "{a: 2.0, b: 2}", {:freq_map, %{?a => 2.0, ?b => 2.0}})
      assert_parses(Parser.argument(), "start", id_value(:start))
    end
  end

  describe "parse instructions" do
    test "parses add/sub/mul/div/mod" do
      tests = [
        {Parser.add_ins(), Mangle.Instructions.Add.opcode(), "add"},
        {Parser.sub_ins(), Mangle.Instructions.Sub.opcode(), "sub"},
        {Parser.mul_ins(), Mangle.Instructions.Mul.opcode(), "mul"},
        {Parser.div_ins(), Mangle.Instructions.Div.opcode(), "div"},
        {Parser.mod_ins(), Mangle.Instructions.Mod.opcode(), "mod"}
      ]

      for {parser, opcode, ins} <- tests do
        assert_parses(
          parser,
          "#{ins} i0, i1",
          {opcode, [i_register(0), i_register(1)]}
        )

        assert_parses(
          parser,
          "#{ins} i2, w.len",
          {opcode, [i_register(2), len_prop(w_register())]}
        )

        assert_parses(
          parser,
          "#{ins} c, 5",
          {opcode, [c_register(), i_value(5)]}
        )

        assert_wont_parse(
          parser,
          "#{ins} w, 5"
        )
      end
    end

    test "parses call_fail" do
      assert_parses(
        Parser.call_fail_ins(),
        "call_fail start",
        {Mangle.Instructions.CallFail.opcode(), [id_value(:start)]}
      )
    end

    test "parses call_ok" do
      assert_parses(
        Parser.call_ok_ins(),
        "call_ok start",
        {Mangle.Instructions.CallOk.opcode(), [id_value(:start)]}
      )
    end

    test "parses call" do
      assert_parses(
        Parser.call_ins(),
        "call start",
        {Mangle.Instructions.Call.opcode(), [id_value(:start)]}
      )
    end

    test "parses comment" do
      assert_parses(
        Parser.comment_ins(),
        ~s|comment "foo"|,
        {Mangle.Instructions.Comment.opcode(), [s_value("foo")]}
      )
    end

    test "parses delete" do
      assert_parses(
        Parser.delete_ins(),
        "delete s0, 1",
        {Mangle.Instructions.Delete.opcode(), [s_register(0), i_value(1), i_value(1)]}
      )

      assert_parses(
        Parser.delete_ins(),
        "delete w, i1",
        {Mangle.Instructions.Delete.opcode(), [w_register(), i_register(1), i_value(1)]}
      )

      assert_parses(
        Parser.delete_ins(),
        "delete s0, 3, 4",
        {Mangle.Instructions.Delete.opcode(), [s_register(0), i_value(3), i_value(4)]}
      )

      assert_parses(
        Parser.delete_ins(),
        "delete s1, 0, i1",
        {Mangle.Instructions.Delete.opcode(), [s_register(1), i_value(0), i_register(1)]}
      )
    end

    test "parses dup" do
      assert_parses(
        Parser.dup_ins(),
        "dup s0, 0, 1",
        {Mangle.Instructions.Dup.opcode(), [s_register(0), i_value(0), i_value(1)]}
      )

      assert_parses(
        Parser.dup_ins(),
        "dup s0, i0, i1",
        {Mangle.Instructions.Dup.opcode(), [s_register(0), i_register(0), i_register(1)]}
      )

      assert_wont_parse(
        Parser.dup_ins(),
        "dup i0, 1, 1"
      )
    end

    test "parses eq/neq" do
      assert_parses(
        Parser.eq_ins(),
        "eq i0, 1",
        {Mangle.Instructions.Eq.opcode(), [i_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.neq_ins(),
        "neq i0, 1",
        {Mangle.Instructions.Neq.opcode(), [i_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.eq_ins(),
        "eq i1, i2",
        {Mangle.Instructions.Eq.opcode(), [i_register(1), i_register(2)]}
      )

      assert_parses(
        Parser.neq_ins(),
        "neq i1, i2",
        {Mangle.Instructions.Neq.opcode(), [i_register(1), i_register(2)]}
      )

      assert_parses(
        Parser.eq_ins(),
        "eq w, s0",
        {Mangle.Instructions.Eq.opcode(), [w_register(), s_register(0)]}
      )

      assert_parses(
        Parser.neq_ins(),
        "neq w, s0",
        {Mangle.Instructions.Neq.opcode(), [w_register(), s_register(0)]}
      )

      assert_wont_parse(
        Parser.eq_ins(),
        "eq i0, w"
      )

      assert_wont_parse(
        Parser.eq_ins(),
        "eq s0, 2"
      )

      assert_wont_parse(
        Parser.eq_ins(),
        "neq i0, w"
      )

      assert_wont_parse(
        Parser.eq_ins(),
        "neq s0, 2"
      )
    end

    test "parses gt/gte/lt/lte" do
      assert_parses(
        Parser.gt_ins(),
        "gt 1, 1",
        {Mangle.Instructions.Gt.opcode(), [i_value(1), i_value(1)]}
      )

      assert_parses(
        Parser.gte_ins(),
        "gte 1, 1",
        {Mangle.Instructions.Gte.opcode(), [i_value(1), i_value(1)]}
      )

      assert_parses(
        Parser.lt_ins(),
        "lt 1, 1",
        {Mangle.Instructions.Lt.opcode(), [i_value(1), i_value(1)]}
      )

      assert_parses(
        Parser.lte_ins(),
        "lte 1, 1",
        {Mangle.Instructions.Lte.opcode(), [i_value(1), i_value(1)]}
      )

      assert_parses(
        Parser.gt_ins(),
        "gt i0, 1",
        {Mangle.Instructions.Gt.opcode(), [i_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.gte_ins(),
        "gte i0, 1",
        {Mangle.Instructions.Gte.opcode(), [i_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.lt_ins(),
        "lt i0, 1",
        {Mangle.Instructions.Lt.opcode(), [i_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.lte_ins(),
        "lte i0, 1",
        {Mangle.Instructions.Lte.opcode(), [i_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.gt_ins(),
        "gt i1, i2",
        {Mangle.Instructions.Gt.opcode(), [i_register(1), i_register(2)]}
      )

      assert_parses(
        Parser.gte_ins(),
        "gte i1, i2",
        {Mangle.Instructions.Gte.opcode(), [i_register(1), i_register(2)]}
      )

      assert_parses(
        Parser.lt_ins(),
        "lt i1, i2",
        {Mangle.Instructions.Lt.opcode(), [i_register(1), i_register(2)]}
      )

      assert_parses(
        Parser.lte_ins(),
        "lte i1, i2",
        {Mangle.Instructions.Lte.opcode(), [i_register(1), i_register(2)]}
      )

      assert_parses(
        Parser.gt_ins(),
        "gt w, s0",
        {Mangle.Instructions.Gt.opcode(), [w_register(), s_register(0)]}
      )

      assert_parses(
        Parser.gte_ins(),
        "gte w, s0",
        {Mangle.Instructions.Gte.opcode(), [w_register(), s_register(0)]}
      )

      assert_parses(
        Parser.lt_ins(),
        "lt w, s0",
        {Mangle.Instructions.Lt.opcode(), [w_register(), s_register(0)]}
      )

      assert_parses(
        Parser.lte_ins(),
        "lte w, s0",
        {Mangle.Instructions.Lte.opcode(), [w_register(), s_register(0)]}
      )

      assert_wont_parse(
        Parser.gt_ins(),
        "gt i0, w"
      )

      assert_wont_parse(
        Parser.gte_ins(),
        "gte i0, w"
      )

      assert_wont_parse(
        Parser.lt_ins(),
        "lt i0, w"
      )

      assert_wont_parse(
        Parser.lte_ins(),
        "lte i0, w"
      )
    end

    test "parses halt" do
      assert_parses(
        Parser.halt_ins(),
        "halt",
        {Mangle.Instructions.Halt.opcode(), [i_value(0)]}
      )

      assert_parses(
        Parser.halt_ins(),
        "halt 0",
        {Mangle.Instructions.Halt.opcode(), [i_value(0)]}
      )
    end

    test "parses inc/dec" do
      assert_parses(
        Parser.inc_ins(),
        "inc i0",
        {Mangle.Instructions.Inc.opcode(), [i_register(0)]}
      )

      assert_wont_parse(
        Parser.inc_ins(),
        "inc w"
      )

      assert_wont_parse(
        Parser.inc_ins(),
        "inc 2"
      )

      assert_parses(
        Parser.dec_ins(),
        "dec i0",
        {Mangle.Instructions.Dec.opcode(), [i_register(0)]}
      )

      assert_wont_parse(
        Parser.dec_ins(),
        "dec w"
      )

      assert_wont_parse(
        Parser.dec_ins(),
        "dec 2"
      )
    end

    test "parses insert" do
      assert_parses(
        Parser.insert_ins(),
        "insert w, 0, 'x'",
        {Mangle.Instructions.Insert.opcode(), [w_register(), i_value(0), c_value(?x)]}
      )

      assert_parses(
        Parser.insert_ins(),
        "insert s0, s0.len, tv",
        {Mangle.Instructions.Insert.opcode(),
         [s_register(0), len_prop(s_register(0)), t_register(:v)]}
      )

      assert_parses(
        Parser.insert_ins(),
        "insert w, c, s0",
        {Mangle.Instructions.Insert.opcode(), [w_register(), c_register(), s_register(0)]}
      )

      assert_parses(
        Parser.insert_ins(),
        ~s|insert w, c, "foo"|,
        {Mangle.Instructions.Insert.opcode(), [w_register(), c_register(), s_value("foo")]}
      )

      assert_parses(
        Parser.insert_ins(),
        "insert w, 0, '-'",
        {Mangle.Instructions.Insert.opcode(), [w_register(), i_value(0), c_value(?-)]}
      )

      assert_parses(
        Parser.insert_ins(),
        "insert w, 0, '\\''",
        {Mangle.Instructions.Insert.opcode(), [w_register(), i_value(0), c_value(?')]}
      )
    end

    test "parses jmp_fail" do
      assert_parses(
        Parser.jmp_fail_ins(),
        "jmp_fail start",
        {Mangle.Instructions.JmpFail.opcode(), [id_value(:start)]}
      )
    end

    test "parses jmp_ok" do
      assert_parses(
        Parser.jmp_ok_ins(),
        "jmp_ok start",
        {Mangle.Instructions.JmpOk.opcode(), [id_value(:start)]}
      )
    end

    test "parses jmp" do
      assert_parses(
        Parser.jmp_ins(),
        "jmp start",
        {Mangle.Instructions.Jmp.opcode(), [id_value(:start)]}
      )
    end

    test "parse load" do
      assert_parses(
        Parser.load_ins(),
        "load i0, 1",
        {Mangle.Instructions.Load.opcode(), [i_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.load_ins(),
        "load i0, i1",
        {Mangle.Instructions.Load.opcode(), [i_register(0), i_register(1)]}
      )

      assert_parses(
        Parser.load_ins(),
        "load i0, w.len",
        {Mangle.Instructions.Load.opcode(), [i_register(0), len_prop(w_register())]}
      )

      assert_parses(
        Parser.load_ins(),
        "load w, in",
        {Mangle.Instructions.Load.opcode(), [w_register(), in_register()]}
      )

      assert_parses(
        Parser.load_ins(),
        ~s|load s0, "foo"|,
        {Mangle.Instructions.Load.opcode(), [s_register(0), s_value("foo")]}
      )

      assert_parses(
        Parser.load_ins(),
        ~s|load s0, s1|,
        {Mangle.Instructions.Load.opcode(), [s_register(0), s_register(1)]}
      )

      assert_parses(
        Parser.load_ins(),
        ~s|load tv, "aeiou"|,
        {Mangle.Instructions.Load.opcode(), [t_register(:v), s_value("aeiou")]}
      )

      assert_parses(
        Parser.load_ins(),
        ~s|load tv, {a:8, e:12}|,
        {Mangle.Instructions.Load.opcode(),
         [t_register(:v), {:freq_map, %{?a => 8.0, ?e => 12.0}}]}
      )
    end

    test "parse _" do
      assert_parses(
        Parser.load_char_ins(),
        "load_char i2, w, 1",
        {Mangle.Instructions.LoadChar.opcode(), [i_register(2), w_register(), i_value(1)]}
      )

      assert_parses(
        Parser.load_char_ins(),
        "load_char i1, s0, w.li",
        {Mangle.Instructions.LoadChar.opcode(),
         [i_register(1), s_register(0), li_prop(w_register())]}
      )
    end

    test "parses match" do
      assert_parses(
        Parser.match_ins(),
        ~s|match w, i0, "foo"|,
        {Mangle.Instructions.Match.opcode(), [w_register(), i_register(0), [s_value("foo")]]}
      )

      assert_parses(
        Parser.match_ins(),
        ~s|match w, i0, i0|,
        {Mangle.Instructions.Match.opcode(), [w_register(), i_register(0), [i_register(0)]]}
      )

      assert_parses(
        Parser.match_ins(),
        ~s|match w, c, s0|,
        {Mangle.Instructions.Match.opcode(), [w_register(), c_register(), [s_register(0)]]}
      )

      assert_parses(
        Parser.match_ins(),
        ~s|match s0, i0, tc, tv|,
        {Mangle.Instructions.Match.opcode(),
         [s_register(0), i_register(0), [t_register(:c), t_register(:v)]]}
      )

      assert_parses(
        Parser.match_ins(),
        ~s|match w, c, tc, ?, tc|,
        {Mangle.Instructions.Match.opcode(),
         [w_register(), c_register(), [t_register(:c), :wildcard, t_register(:c)]]}
      )
    end

    # test "parses ireg" do
    #   assert_parses(
    #     Parser.ireg_ins(),
    #     "ireg m0, r, 0",
    #     {Mangle.Instructions.Ireg.opcode(), []}
    #   )
    # end

    test "parses move" do
      assert_parses(
        Parser.move_ins(),
        ~s|move w, 0, w.li|,
        {Mangle.Instructions.Move.opcode(), [w_register(), i_value(0), li_prop(w_register())]}
      )

      assert_parses(
        Parser.move_ins(),
        ~s|move s0, c, 0|,
        {Mangle.Instructions.Move.opcode(), [s_register(0), c_register(), i_value(0)]}
      )
    end

    test "parses not" do
    end

    test "parses or" do
    end

    test "parses replace" do
      assert_parses(
        Parser.replace_ins(),
        ~s|replace w, 0, 'z'|,
        {Mangle.Instructions.Replace.opcode(), [w_register(), i_value(0), c_value(?z)]}
      )

      assert_parses(
        Parser.replace_ins(),
        ~s|replace s0, c, tv|,
        {Mangle.Instructions.Replace.opcode(), [s_register(0), c_register(), t_register(:v)]}
      )
    end

    test "parses ret" do
      assert_parses(
        Parser.ret_ins(),
        ~s|ret|,
        {Mangle.Instructions.Ret.opcode(), []}
      )
    end

    test "parses reverse" do
      assert_parses(
        Parser.reverse_ins(),
        ~s|reverse w|,
        {Mangle.Instructions.Reverse.opcode(), [w_register()]}
      )

      assert_parses(
        Parser.reverse_ins(),
        ~s|reverse s0, 0, 3|,
        {Mangle.Instructions.Reverse.opcode(), [s_register(0), i_value(0), i_value(3)]}
      )

      assert_parses(
        Parser.reverse_ins(),
        ~s|reverse w, c, i1|,
        {Mangle.Instructions.Reverse.opcode(), [w_register(), c_register(), i_register(1)]}
      )

      assert_wont_parse(
        Parser.reverse_ins(),
        ~s|reverse i0|
      )

      assert_wont_parse(
        Parser.reverse_ins(),
        ~s|reverse f0, 0, 1|
      )
    end

    test "parses rotl/rotr" do
      assert_parses(
        Parser.rotl_ins(),
        "rotl s0",
        {Mangle.Instructions.Rotl.opcode(), [s_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.rotl_ins(),
        "rotl w, 3",
        {Mangle.Instructions.Rotl.opcode(), [w_register(), i_value(3)]}
      )

      assert_parses(
        Parser.rotr_ins(),
        "rotr w",
        {Mangle.Instructions.Rotr.opcode(), [w_register(), i_value(1)]}
      )

      assert_parses(
        Parser.rotr_ins(),
        "rotr s0, 2",
        {Mangle.Instructions.Rotr.opcode(), [s_register(0), i_value(2)]}
      )
    end

    test "parses load with flag registers" do
      assert_parses(
        Parser.load_ins(),
        "load f0, true",
        {Mangle.Instructions.Load.opcode(), [f_register(0), b_value(true)]}
      )

      assert_parses(
        Parser.load_ins(),
        "load f0, false",
        {Mangle.Instructions.Load.opcode(), [f_register(0), b_value(false)]}
      )

      assert_parses(
        Parser.load_ins(),
        "load f0, 1",
        {Mangle.Instructions.Load.opcode(), [f_register(0), i_value(1)]}
      )

      assert_parses(
        Parser.load_ins(),
        "load f0, i0",
        {Mangle.Instructions.Load.opcode(), [f_register(0), i_register(0)]}
      )
    end

    test "parses shuffle" do
      assert_parses(
        Parser.shuffle_ins(),
        "shuffle w",
        {Mangle.Instructions.Shuffle.opcode(), [w_register()]}
      )

      assert_parses(
        Parser.shuffle_ins(),
        "shuffle s0, 1, s0.li",
        {Mangle.Instructions.Shuffle.opcode(),
         [s_register(0), i_value(1), li_prop(s_register(0))]}
      )

      assert_parses(
        Parser.shuffle_ins(),
        "shuffle w, c, i1",
        {Mangle.Instructions.Shuffle.opcode(), [w_register(), c_register(), i_register(1)]}
      )

      assert_wont_parse(
        Parser.shuffle_ins(),
        "shuffle i0"
      )

      assert_wont_parse(
        Parser.shuffle_ins(),
        "shuffle f0"
      )
    end

    test "parses swap" do
      assert_parses(
        Parser.swap_ins(),
        "swap w, 0, w.li",
        {Mangle.Instructions.Swap.opcode(), [w_register(), i_value(0), li_prop(w_register())]}
      )

      assert_parses(
        Parser.swap_ins(),
        "swap s0, 1, 2",
        {Mangle.Instructions.Swap.opcode(), [s_register(0), i_value(1), i_value(2)]}
      )
    end

    test "parses testf" do
      assert_parses(
        Parser.testf_ins(),
        "testf f0",
        {Mangle.Instructions.Testf.opcode(), [f_register(0)]}
      )

      assert_wont_parse(
        Parser.testf_ins(),
        "testf s0"
      )

      assert_wont_parse(
        Parser.testf_ins(),
        "testf i0"
      )
    end
  end

  describe "parse/1 minimal programs" do
    test "parses minimal program with start and halt" do
      source = """
      start:
        halt
      """

      assert_parses(
        Parser.block(),
        source,
        %Mangle.Parser.Block{
          label: "start",
          instructions: [halt_ins()]
        }
      )
    end

    test "parses program without trailing newline" do
      source = "start:\n  halt"

      assert {:ok, %Program{labels: labels} = program} = Parser.parse(source)
      assert labels == %{"start" => 0}

      assert_program(program, [halt_ins()])
    end
  end

  describe "parse/1 multi-instruction programs" do
    test "parses multiple instructions in one block" do
      source = """
      start:
        load i0, 3
        inc i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert program.labels == %{"start" => 0}

      assert_program(
        program,
        [
          load_ins(i_register(0), i_value(3)),
          inc_ins(i_register(0)),
          halt_ins()
        ]
      )
    end

    test "parses multiple blocks" do
      source = """
      start:
        load i0, 1
        jmp done

      done:
        halt
      """

      assert {:ok, %Program{labels: labels} = program} = Parser.parse(source)
      assert labels == %{"start" => 0, "done" => 2}

      assert_program(program, [
        load_ins(i_register(0), i_value(1)),
        jmp_ins(2),
        halt_ins()
      ])
    end
  end

  describe "parse/1 comments and whitespace" do
    test "handles line comments" do
      source = """
      # This is a comment
      start:
        halt
      """

      assert {:ok, _} = Parser.parse(source)
    end

    test "handles inline comments" do
      source = """
      start:
        halt  # stop execution
      """

      assert {:ok, _} = Parser.parse(source)
    end

    test "handles blank lines" do
      source = """

      start:

        halt

      """

      assert {:ok, _} = Parser.parse(source)
    end

    test "handles mixed indentation" do
      source = """
      start:
      halt
      """

      assert {:ok, _} = Parser.parse(source)
    end
  end

  describe "parse/1 jump instructions with arguments" do
    test "parses jmp with label argument" do
      source = """
      start:
        jmp done
      done:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [jmp_ins(1), halt_ins()])
    end

    test "parses jmp_table with multiple label arguments" do
      source = """
      start:
        load i0, 1
        jmp_table i0, case_0, case_1, case_2

      case_0:
        load i1, 0
        jmp done

      case_1:
        load i1, 1
        jmp done

      case_2:
        load i1, 2
        jmp done

      done:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      # jmp_table should resolve all labels in its targets list
      # case_0 is at PC 2, case_1 at PC 4, case_2 at PC 6
      assert_program(program, [
        load_ins(i_register(0), i_value(1)),
        jmp_table_ins(i_register(0), [2, 4, 6]),
        load_ins(i_register(1), i_value(0)),
        jmp_ins(8),
        load_ins(i_register(1), i_value(1)),
        jmp_ins(8),
        load_ins(i_register(1), i_value(2)),
        jmp_ins(8),
        halt_ins()
      ])
    end

    test "parses jmp_ok with label argument" do
      source = """
      start:
        jmp_ok done
      done:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [jmp_ok_ins(1), halt_ins()])
    end

    test "parses jmp_fail with label argument" do
      source = """
      start:
        jmp_fail done
      done:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [jmp_fail_ins(1), halt_ins()])
    end
  end

  describe "parse/1 call/ret instructions" do
    test "parses call with label argument" do
      source = """
      start:
        call subroutine
        halt
      subroutine:
        ret
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [call_ins(2), halt_ins(), ret_ins()])
    end

    test "parses ret with no arguments" do
      source = """
      start:
        ret
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [ret_ins()])
    end

    test "subroutine that doubles a register" do
      source = """
      start:
        load i0, 5
        call double_i0
        halt

      double_i0:
        add i0, i0
        ret
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program)

      {i0, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert i0 == 10
    end

    test "recursive subroutine" do
      source = """
      start:
        load i0, 3
        load i1, 0
        call count_down
        halt

      count_down:
        eq i0, 0
        jmp_ok done
        inc i1
        dec i0
        call count_down
      done:
        ret
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program)

      {i0, _} = Mangle.VM.State.get_register(result, i_register(0))
      {i1, _} = Mangle.VM.State.get_register(result, i_register(1))
      assert i0 == 0
      assert i1 == 3
    end

    test "rejects call without label" do
      source = """
      start:
        call
      """

      assert {:error, _} = Parser.parse(source)
    end

    test "rejects call with integer instead of label" do
      source = """
      start:
        call 5
      """

      assert {:error, _} = Parser.parse(source)
    end
  end

  describe "parse/1 error cases" do
    test "missing start block" do
      source = """
      other:
        halt
      """

      assert {:error, {:missing_start_block, _}} = Parser.parse(source)
    end

    test "program with no label produces helpful error" do
      source = """
      # Shuffle the last rand chars

      load w, in
      halt
      """

      assert {:error, errors} = Parser.parse(source)
      error_message = Parser.format_errors(errors, source)
      assert error_message =~ "start:"
      assert error_message =~ "label"
    end

    test "unknown opcode" do
      source = """
      start:
        unknown_instruction
      """

      assert {:error, [{:unknown_opcode, {_, _}, "unknown_instruction"}]} = Parser.parse(source)
    end

    test "missing argument after instruction produces helpful error" do
      source = """
      start:
        load i0
      """

      assert {:error, errors} = Parser.parse(source)
      error_message = Parser.format_errors(errors, source)
      assert error_message =~ "line 2"
    end

    test "duplicate label" do
      source = """
      start:
        halt

      start:
        halt
      """

      assert {:error, {:duplicate_label, "start", _, _}} = Parser.parse(source)
    end

    test "undefined label in jmp" do
      source = """
      start:
        jmp nonexistent
      """

      assert {:error, {:undefined_label, "nonexistent", 2, 7}} = Parser.parse(source)
    end

    test "missing argument for jmp" do
      source = """
      start:
        jmp
      """

      assert {:error, _} = Parser.parse(source)
    end

    test "wrong argument type for jmp - integer instead of label" do
      source = """
      start:
        jmp 5
      """

      assert {:error, [{:invalid_argument, {_, _}, {:jmp, reason}}]} = Parser.parse(source)
      assert reason =~ "Got 5"
    end

    test "unterminated char literal produces helpful error" do
      source = """
      start:
        load ta, {aqx: 1, be: 2}
        load w, in
        load i0, '\\'
        halt
      """

      assert {:error, errors} = Parser.parse(source)
      error_message = Parser.format_errors(errors, source)
      assert error_message =~ "line 4"
      assert error_message =~ "character literal"
      refute error_message =~ "choice<"
    end

    test "unterminated simple char literal produces helpful error" do
      source = """
      start:
        load i0, 'a
        halt
      """

      assert {:error, errors} = Parser.parse(source)
      error_message = Parser.format_errors(errors, source)
      assert error_message =~ "line 2"
      assert error_message =~ "character literal"
    end
  end

  describe "parse/1 complex programs" do
    test "reverse and register operations program" do
      source = """
      start:
        load w, in
        load c, 0
        load i0, w.len
        dec i0
        reverse w
        halt
      """

      assert {:ok, %Program{labels: labels} = program} = Parser.parse(source)
      assert labels == %{"start" => 0}

      assert_program(program, [
        load_ins(w_register(), in_register()),
        load_ins(c_register(), i_value(0)),
        load_ins(i_register(0), len_prop(w_register())),
        dec_ins(i_register(0)),
        reverse_ins(w_register()),
        halt_ins()
      ])
    end

    test "program with conditional jump" do
      source = """
      start:
        load i0, 0
        eq i0, 0
        jmp_ok done
        jmp error
      error:
        halt 1
      done:
        halt
      """

      assert {:ok, %Program{labels: labels} = program} = Parser.parse(source)
      assert labels == %{"start" => 0, "error" => 4, "done" => 5}

      assert_program(program, [
        load_ins(i_register(0), i_value(0)),
        eq_ins(i_register(0), i_value(0)),
        jmp_ok_ins(5),
        jmp_ins(4),
        halt_ins(i_value(1)),
        halt_ins()
      ])
    end

    test "program using r register for random values" do
      source = """
      start:
        load r, 42
        load i0, r
        load i1, r
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(r_register(), i_value(42)),
        load_ins(i_register(0), r_register()),
        load_ins(i_register(1), r_register()),
        halt_ins()
      ])
    end

    test "program using r register with string seed" do
      source = """
      start:
        load r, "foo"
        load i0, r
        halt i0
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(r_register(), s_value("foo")),
        load_ins(i_register(0), r_register()),
        halt_ins(i_register(0))
      ])
    end

    test "program using r register with w seeds based on current word" do
      source = """
      start:
        load w, in
        load r, w
        load i0, r
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(w_register(), in_register()),
        load_ins(r_register(), w_register()),
        load_ins(i_register(0), r_register()),
        halt_ins()
      ])

      # Different words should produce different random sequences
      # state_hello = Mangle.VM.State.from_word("Hello")
      # state_world = Mangle.VM.State.from_word("World")

      %{status: :ok, state: result_hello} = Runner.run(program, "hello")
      %{status: :ok, state: result_world} = Runner.run(program, "world")

      {val_hello, _} = Mangle.VM.State.get_register(result_hello, i_register(0))
      {val_world, _} = Mangle.VM.State.get_register(result_world, i_register(0))

      assert val_hello != val_world

      # Same word should produce same random sequence
      %{status: :ok, state: result_hello_2} = Runner.run(program, "hello")
      {val_hello2, _} = Mangle.VM.State.get_register(result_hello_2, i_register(0))

      assert val_hello == val_hello2
    end
  end

  describe "integration with Runner" do
    test "parsed reverse program executes correctly" do
      source = """
      start:
        load w, in
        reverse w
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "Planet")
      assert State.to_word(result) == "tenalp"
    end

    test "parsed register operations program executes correctly" do
      source = """
      start:
        load i0, 5
        inc i0
        dec i0
        dec i0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "")

      {i0, _} = State.get_register(result, i_register(0))
      assert i0 == 4
    end

    test "parsed program with jump executes correctly" do
      source = """
      start:
        load i0, 5
        eq i0, 5
        jmp_ok done

      skip_this:
        inc i0

      done:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "")

      # Should skip the inc (jump taken because eq is true)
      {i0, _} = State.get_register(result, i_register(0))
      assert i0 == 5
    end
  end

  describe "parse register instructions" do
    test "parses load with integer argument" do
      source = """
      start:
        load i0, 42
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(i_register(0), i_value(42)),
        halt_ins()
      ])
    end

    test "parses load with len property" do
      source = """
      start:
        load i0, w.len
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [load_ins(i_register(0), len_prop(w_register())), halt_ins()])
    end

    test "parses load with li property" do
      source = """
      start:
        load i0, w.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [load_ins(i_register(0), li_prop(w_register())), halt_ins()])
    end

    test "parses load r with w" do
      source = """
      start:
        load r, w
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [load_ins(r_register(), w_register()), halt_ins()])
    end

    test "parses load with register source" do
      source = """
      start:
        load i0, c
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert_program(program, [load_ins(i_register(0), c_register()), halt_ins()])
    end

    test "parses math instructions" do
      source = """
      start:
        inc i0
        dec i0
        add i0, 5
        sub i0, 3
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        inc_ins(i_register(0)),
        dec_ins(i_register(0)),
        add_ins(i_register(0), i_value(5)),
        sub_ins(i_register(0), i_value(3)),
        halt_ins()
      ])
    end

    test "parses comparison instructions" do
      source = """
      start:
        eq i0, 5
        neq i0, 3
        lt i0, 2
        lte i0, 1
        gt i0, 0
        gte i0, 0
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        eq_ins(i_register(0), i_value(5)),
        neq_ins(i_register(0), i_value(3)),
        lt_ins(i_register(0), i_value(2)),
        lte_ins(i_register(0), i_value(1)),
        gt_ins(i_register(0), i_value(0)),
        gte_ins(i_register(0), i_value(0)),
        halt_ins()
      ])
    end

    test "parsed loop program executes correctly" do
      source = """
      # Count up to 5
      start:
        load w, in
        load i0, 0
      loop:
        gte i0, 5
        jmp_ok done
        inc i0
        jmp loop

      done:
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")
      assert {5, _} = Mangle.VM.State.get_register(result, i_register(0))
    end

    test "load rejects missing arguments" do
      source = """
      start:
        load i0
        halt
      """

      assert {:error, _} = Parser.parse(source)
    end

    test "eq rejects identifier instead of integer" do
      source = """
      start:
        eq i0, somewhere
      somewhere:
        halt
      """

      assert {:error, [{:invalid_argument, {_, _}, {:eq, _reason}}]} = Parser.parse(source)
    end
  end

  describe "string literal parsing" do
    test "string literal parses correctly for table register" do
      source = """
      start:
        load tv, "aeiou"
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(t_register(:v), s_value("aeiou")),
        halt_ins()
      ])

      %{status: :ok, state: result} = Runner.run(program, "test")

      {:ok, char_table} = Mangle.VM.State.get_char_table(result, :v)
      assert ~c"aeiou" == char_table.chars
    end
  end

  describe "frequency map parsing" do
    test "frequency map parses correctly for table register" do
      source = """
      start:
        load tc, {a:2.93, e:4.54}
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(t_register(:c), {:freq_map, %{?a => 2.93, ?e => 4.54}}),
        halt_ins()
      ])
    end

    test "frequency map with integer weights" do
      source = """
      start:
        load tc, {a:1, e:2, i:3}
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(t_register(:c), {:freq_map, %{?a => 1, ?e => 2, ?i => 3}}),
        halt_ins()
      ])
    end

    test "frequency map with digraph keys" do
      source = """
      start:
        load tc, {sh:2, th:1, a:3}
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(t_register(:c), {:freq_map, %{{?s, ?h} => 2, {?t, ?h} => 1, ?a => 3}}),
        halt_ins()
      ])
    end

    test "frequency map with trigraph keys" do
      source = """
      start:
        load tc, {kth:2, shr:1}
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(t_register(:c), {:freq_map, %{{?k, ?t, ?h} => 2, {?s, ?h, ?r} => 1}}),
        halt_ins()
      ])
    end

    test "frequency map with mixed single, digraph, and trigraph keys" do
      source = """
      start:
        load tc, {a:1, sh:2, kth:3}
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(t_register(:c), {:freq_map, %{?a => 1, {?s, ?h} => 2, {?k, ?t, ?h} => 3}}),
        halt_ins()
      ])
    end

    test "frequency map with hyphen and apostrophe" do
      source = """
      start:
        load ta, {a-x: 1, q'l: 1}
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      assert_program(program, [
        load_ins(t_register(:a), {:freq_map, %{{?a, ?-, ?x} => 1, {?q, ?', ?l} => 1}}),
        halt_ins()
      ])
    end

    test "frequency map rejects 4+ character keys" do
      source = """
      start:
        load tc, {abcd:1}
        halt
      """

      assert {:error, _} = Parser.parse(source)
    end
  end

  describe "character table integration" do
    test "parsed program: load and read from vowel table" do
      source = """
      start:
        load tv, "aeiou"
        load r, 42
        load i0, tv
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")

      # i0 should contain a vowel char code
      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert value in [?a, ?e, ?i, ?o, ?u]
    end

    test "parsed program: string seed produces reproducible results" do
      source = """
      start:
        load tv, "aeiou"
        load r, "my_seed"
        load i0, tv
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      # Run the same program twice
      %{status: :ok, state: result_1} = Runner.run(program, "test")
      %{status: :ok, state: result_2} = Runner.run(program, "test")

      # Both should produce the same result
      {value_1, _} = Mangle.VM.State.get_register(result_1, i_register(0))
      {value_2, _} = Mangle.VM.State.get_register(result_2, i_register(0))
      assert value_1 == value_2
      assert value_1 in [?a, ?e, ?i, ?o, ?u]
    end

    test "parsed program: random vowel selection from table" do
      source = """
      start:
        load tv, "aeiou"
        load r, 42
        load i0, tv
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")

      # i0 should contain a randomly selected vowel
      {i0, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert i0 in [?a, ?e, ?i, ?o, ?u]
    end

    test "parsed program: weighted frequency selection" do
      # e has 9x weight of a, so statistically e should appear ~90% of time
      source = """
      start:
        load tc, {e:9, a:1}
        # r will get seeded by the test runner
        load i0, tc
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)

      # Run 100 times with different seeds, count outcomes
      counts =
        Enum.reduce(1..100, %{?e => 0, ?a => 0}, fn seed, acc ->
          # state =
          #   Mangle.VM.State.from_word("test")
          #   |> Mangle.VM.State.put_register(r_register(), seed * 12345)

          %{status: :ok, state: result} =
            Runner.run(program, "test", [], %{
              init_registers: [{:integer, :rand, seed * 12345}]
            })

          {char, _} = Mangle.VM.State.get_register(result, i_register(0))
          Map.update!(acc, char, &(&1 + 1))
        end)

      # e should be selected significantly more often than a
      assert counts[?e] > counts[?a] * 2,
             "Expected e to be selected more often: e=#{counts[?e]}, a=#{counts[?a]}"
    end

    test "error: reading from uninitialized table halts" do
      source = """
      start:
        load r, 42
        load i0, tv
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: {:error, :vm_error}, state: result} = Runner.run(program, "test")

      # Should have error set
      assert result.error != nil
      assert result.error =~ "uninitialized"
    end

    test "parsed program: trigraph insertion from table" do
      source = """
      start:
        load w, in
        load ta, {kth:1}
        insert w, 0, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "planet")

      # Should have no errors
      assert result.error == nil

      # Word should have trigraph "kth" inserted at position 0
      # Case mask at position 0 is :upper (from 'P'), so "kth" becomes "Kth"
      assert Mangle.VM.State.to_word(result) == "kthplanet"
    end

    test "parsed program: mixed graphemes in table (single, digraph, trigraph)" do
      source = """
      start:
        load w, in
        load ta, {a:1, sh:1, kth:1}
        load r, 12345
        insert w, 0, ta
        insert w, w.len, ta
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")

      # Should have no errors
      assert result.error == nil

      # Word should have graphemes inserted
      word = Mangle.VM.State.to_word(result)
      # First insertion at 0, second at end - both random selections from {a, sh, kth}
      # At least "?test" where ? is 1-3 chars
      assert String.length(word) >= 5
      assert String.starts_with?(word |> String.downcase(), ["atest", "shtest", "kthtest"])
    end
  end

  describe "table register parsing" do
    test "all 26 table registers are defined" do
      load_statements =
        ?a..?z
        |> Enum.map_join("\n\t", fn char -> "load t#{<<char::utf8>>}, \"#{<<char::utf8>>}\"" end)

      source = """
      start:
        #{load_statements}

        halt
      """

      load_instructions =
        ?a..?z
        |> Enum.map(fn char ->
          load_ins(
            t_register(<<char::utf8>> |> String.to_atom()),
            s_value(String.to_charlist(<<char::utf8>>))
          )
        end)

      expected_program = load_instructions ++ [halt_ins()]

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert expected_program == program_list(program)
    end

    test "t0 is not a valid table register" do
      source = """
      start:
        load t0, "aeiou"
        halt
      """

      assert {:error, [{:invalid_argument, {_, _}, {:load, reason}}]} = Parser.parse(source)
      assert reason =~ "Got t0"
    end
  end

  describe "string register parsing" do
    test "s0s-9 is recognized as a valid register" do
      load_statements =
        0..9
        |> Enum.map_join("\n\t", fn idx -> "load s#{idx}, \"hello\"" end)

      source = """
      start:
        #{load_statements}
        halt
      """

      load_instructions = 0..9 |> Enum.map(&load_ins(s_register(&1), s_value("hello")))
      expected_program = load_instructions ++ [halt_ins()]

      assert {:ok, %Program{} = program} = Parser.parse(source)
      assert ^expected_program = program_list(program)
    end
  end

  describe "word register parsing" do
    test "w is parsed as identifier" do
      # Verify 'w' can be parsed as an identifier (future instructions will use it)
      # For now, test that it doesn't cause parse errors when encountered
      source = """
      start:
        halt
      """

      # This test verifies the parser doesn't crash on basic programs
      # The 'w' identifier will be used in Stage 2+ instructions
      assert {:ok, _} = Parser.parse(source)
    end

    test "w is not a valid numeric value source" do
      # w cannot be used where we expect a numeric value (like add i0, VALUE)
      source = """
      start:
        add i0, w
        halt
      """

      assert {:error, [{:invalid_argument, {_line, _col}, {:add, reason}}]} =
               Parser.parse(source)

      assert reason =~ "Got i0, w"
    end
  end

  describe "string register execution" do
    test "load s0, w stores current word" do
      source = """
      start:
        load w, in
        load s0, w
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "Hello")

      {value, _} = Mangle.VM.State.get_register(result, s_register(0))
      assert value == ~c"hello"
    end

    test "load s0, \"literal\" stores literal string" do
      source = """
      start:
        load s0, "test"
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "Hello")

      {value, _} = Mangle.VM.State.get_register(result, s_register(0))
      assert value == ~c"test"
    end

    test "load s0, s1 copies between string registers" do
      source = """
      start:
        load s1, "source"
        load s0, s1
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")

      {value, _} = Mangle.VM.State.get_register(result, s_register(0))
      assert value == ~c"source"
    end

    test "load i0, s0.len gets string register length" do
      source = """
      start:
        load s0, "hello"
        load i0, s0.len
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")

      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert value == 5
    end

    test "s0.len returns 0 for empty string register" do
      source = """
      start:
        load i0, s0.len
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")

      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert value == 0
    end

    test "s0.li returns last index of string register" do
      source = """
      start:
        load s0, "hello"
        load i0, s0.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")

      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      # "hello" has 5 chars, so last index is 4
      assert value == 4
    end

    test "s0.li returns 0 for single char string" do
      source = """
      start:
        load s0, "x"
        load i0, s0.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "test")

      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert value == 0
    end

    test "w.len returns word buffer length" do
      source = """
      start:
        load w, in
        load i0, w.len
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "hello")

      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert value == 5
    end

    test "w.li returns last index of word buffer" do
      source = """
      start:
        load w, in
        load i0, w.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "hello")

      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      # "hello" has 5 chars, so last index is 4
      assert value == 4
    end

    test "w.li returns 0 for single char word" do
      source = """
      start:
        load w, in
        load i0, w.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      %{status: :ok, state: result} = Runner.run(program, "x")

      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert value == 0
    end

    test "w.li returns 0 for empty word buffer" do
      source = """
      start:
        load i0, w.li
        halt
      """

      assert {:ok, %Program{} = program} = Parser.parse(source)
      # Note: w is empty because we didn't load w, in
      %{status: :ok, state: result} = Runner.run(program, "ignored")

      {value, _} = Mangle.VM.State.get_register(result, i_register(0))
      assert value == 0
    end
  end
end
