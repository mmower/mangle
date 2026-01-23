defmodule Mangle.GuardsTest do
  use ExUnit.Case
  use PropCheck

  import Mangle.Guards
  import Mangle.ProgHelper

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
      # Must use the helper function here because of a limitation of the Elixir
      # type system.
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
end
