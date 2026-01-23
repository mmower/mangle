defmodule Mangle.Guards do
  defguard is_program(term) when is_tuple(term)

  defguard is_identifier(term)
           when is_tuple(term) and tuple_size(term) == 2 and elem(term, 0) == :identifier

  defguard is_string_value(term)
           when is_tuple(term) and tuple_size(term) == 2 and elem(term, 0) == :string

  defguard is_char_value(term)
           when is_tuple(term) and tuple_size(term) == 2 and elem(term, 0) == :char

  defguard is_numeric_value(term)
           when is_tuple(term) and tuple_size(term) == 2 and elem(term, 0) == :integer

  defguard is_boolean_value(term)
           when is_tuple(term) and tuple_size(term) == 2 and elem(term, 0) == :boolean

  defguard is_string_list(term)
           when is_tuple(term) and tuple_size(term) == 2 and elem(term, 0) == :string_list

  defguard is_register(term) when is_tuple(term) and elem(term, 0) == :register

  defguard is_flag_register(term) when is_register(term) and elem(term, 1) == :flag

  defguard is_general_register(term)
           when is_register(term) and elem(term, 1) in [:index, :string, :flag]

  defguard is_index_register(term) when is_register(term) and elem(term, 1) == :index
  defguard is_string_register(term) when is_register(term) and elem(term, 1) == :string
  defguard is_word_register(term) when is_string_register(term) and elem(term, 2) == :word
  defguard is_in_register(term) when is_string_register(term) and elem(term, 2) == :in
  defguard is_rand_register(term) when is_index_register(term) and elem(term, 2) == :rand
  defguard is_cursor_register(term) when is_index_register(term) and elem(term, 2) == :cursor

  defguard is_table_register(term) when is_register(term) and elem(term, 1) == :table
  defguard is_match_register(term) when is_register(term) and elem(term, 1) == :match

  defguard is_freq_map(term)
           when is_tuple(term) and tuple_size(term) == 2 and elem(term, 0) == :freq_map and
                  is_map(elem(term, 1))

  defguard is_string_source(term)
           when is_string_register(term) or is_string_value(term)

  defguard is_char_source(term)
           when is_index_register(term) or is_table_register(term) or is_char_value(term) or
                  is_numeric_value(term) or
                  term == :wildcard

  defguard is_string_target(term)
           when is_word_register(term) or is_string_register(term)

  defguard is_index_prop(term)
           when is_tuple(term) and tuple_size(term) == 3 and elem(term, 0) == :prop and
                  elem(term, 2) in [:len, :li]

  defguard is_index_value(term)
           when is_index_register(term) or is_table_register(term) or is_numeric_value(term) or
                  is_char_value(term) or
                  is_index_prop(term)

  # Values that can be loaded into flag registers (with boolean coercion)
  defguard is_flag_value(term)
           when is_boolean_value(term) or is_numeric_value(term) or is_index_register(term) or
                  is_flag_register(term) or is_index_prop(term)

  def index_value?(term) when is_index_value(term), do: true
  def index_value?(_), do: false
end
