defmodule Mangle.Describe do
  alias Mangle.CharTable

  def describe_arguments(args) when is_list(args),
    do: Enum.map_join(args, ", ", &describe_argument/1)

  def describe_arguments(arg), do: describe_argument(arg)

  def describe_argument(args) when is_list(args),
    do: Enum.map_join(args, ", ", &describe_argument/1)

  def describe_argument(:wildcard), do: "?"
  def describe_argument({:identifier, id}), do: id
  def describe_argument({:integer, n}), do: Integer.to_string(n)
  def describe_argument({:char, c}), do: "'#{<<c::utf8>>}'"
  def describe_argument({:string, chars}), do: ~s|"#{List.to_string(chars)}"|

  def describe_argument({:freq_map, fm}) do
    {:ok, char_table} = CharTable.from_frequencies(fm)
    CharTable.format(char_table, true)
  end

  def describe_argument({:register, :index, :rand}), do: "r"
  def describe_argument({:register, :index, :cursor}), do: "c"
  def describe_argument({:register, :string, :word}), do: "w"
  def describe_argument({:register, :index, i}), do: "i#{i}"
  def describe_argument({:register, :string, :in}), do: "in"
  def describe_argument({:register, :string, i}), do: "s#{i}"
  def describe_argument({:register, :flag, :condition}), do: "cf"
  def describe_argument({:register, :flag, i}), do: "f#{i}"
  def describe_argument({:register, :table, i}), do: "t#{i}"
  def describe_argument({:register, :match, index}), do: "m#{index}"
  def describe_argument({:prop, register, prop}), do: "#{describe_argument(register)}.#{prop}"

  def describe_argument({:string_list, strings}) when is_list(strings),
    do: "[#{describe_arguments(strings)}]"

  def register_name({:register, :index, :cursor}), do: "c"
  def register_name({:register, :index, :rand}), do: "r"
  def register_name({:register, :index, index}), do: "i#{index}"
  def register_name({:register, :string, :in}), do: "in"
  def register_name({:register, :string, :word}), do: "w"
  def register_name({:register, :string, index}), do: "s#{index}"
  def register_name({:register, :flag, :condition}), do: "cf"
  def register_name({:register, :flag, index}), do: "f#{index}"
  def register_name({:register, :table, index}), do: "t#{index}"
  def register_name({:register, :match, index}), do: "m#{index}"
end
