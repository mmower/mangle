defmodule Mangle.ProgHelper do
  alias Mangle.Program

  # Helpers for creating register references & instructions
  def i_register(idx), do: {:register, :index, idx}
  def f_register(idx), do: {:register, :flag, idx}
  def c_register, do: i_register(:cursor)
  def r_register, do: i_register(:rand)
  def s_register(idx), do: {:register, :string, idx}
  def t_register(idx), do: {:register, :table, idx}
  def m_register(idx), do: {:register, :match, idx}
  def w_register, do: s_register(:word)
  def in_register, do: s_register(:in)

  def len_prop(register), do: {:prop, register, :len}
  def li_prop(register), do: {:prop, register, :li}

  def id_value(i) when is_binary(i), do: {:identifier, i}
  def id_value(i) when is_atom(i), do: {:identifier, Atom.to_string(i)}
  def i_value(v), do: {:integer, v}
  def b_value(v), do: {:boolean, v}
  def c_value(c), do: {:char, c}
  def s_value(s) when is_binary(s), do: {:string, String.to_charlist(s)}
  def s_value(s) when is_list(s), do: {:string, s}

  def halt_ins(exit_value), do: {Mangle.Instructions.Halt.opcode(), [exit_value]}
  def halt_ins, do: halt_ins(i_value(0))

  def eq_ins(register, value), do: {Mangle.Instructions.Eq.opcode(), [register, value]}
  def neq_ins(register, value), do: {Mangle.Instructions.Neq.opcode(), [register, value]}
  def gt_ins(register, value), do: {Mangle.Instructions.Gt.opcode(), [register, value]}
  def gte_ins(register, value), do: {Mangle.Instructions.Gte.opcode(), [register, value]}
  def lt_ins(register, value), do: {Mangle.Instructions.Lt.opcode(), [register, value]}
  def lte_ins(register, value), do: {Mangle.Instructions.Lte.opcode(), [register, value]}

  def add_ins(register, value), do: {Mangle.Instructions.Add.opcode(), [register, value]}
  def sub_ins(register, value), do: {Mangle.Instructions.Sub.opcode(), [register, value]}
  def div_ins(register, value), do: {Mangle.Instructions.Div.opcode(), [register, value]}
  def mod_ins(register, value), do: {Mangle.Instructions.Mod.opcode(), [register, value]}

  def inc_ins(register), do: {Mangle.Instructions.Inc.opcode(), [register]}
  def dec_ins(register), do: {Mangle.Instructions.Dec.opcode(), [register]}

  def load_ins(register, value), do: {Mangle.Instructions.Load.opcode(), [register, value]}
  def reverse_ins(register), do: {Mangle.Instructions.Reverse.opcode(), [register]}

  def delete_ins(register, index, count),
    do: {Mangle.Instructions.Delete.opcode(), [register, index, count]}

  def call_ins(pc), do: {Mangle.Instructions.Call.opcode(), [i_value(pc)]}
  def ret_ins(), do: {Mangle.Instructions.Ret.opcode(), []}

  def jmp_ins(pc), do: {Mangle.Instructions.Jmp.opcode(), [i_value(pc)]}
  def jmp_fail_ins(pc), do: {Mangle.Instructions.JmpFail.opcode(), [i_value(pc)]}
  def jmp_ok_ins(pc), do: {Mangle.Instructions.JmpOk.opcode(), [i_value(pc)]}

  def jmp_table_ins(index, targets) when is_list(targets),
    do: {Mangle.Instructions.JmpTable.opcode(), [index, Enum.map(targets, &i_value/1)]}

  def make_program(instructions) when is_list(instructions) do
    %Program{instructions: List.to_tuple(instructions)}
  end
end
