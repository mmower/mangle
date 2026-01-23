defmodule Mangle.Trace do
  @moduledoc """
  Formats execution traces from the Mangle VM runner.

  A trace is a list of entries, where each entry captures one instruction execution:
  - `pc` - program counter before execution
  - `instruction` - the `{opcode, args}` tuple that ran
  - `state_before` - VM state before execution
  - `state_after` - VM state after execution

  Output format is a columnar table:
  ```
  PC | F | Instruction          | Word   | Changes
  ---+---+----------------------+--------+--------
  00 | T | load i0, 42          | "Hi"   | i0: 0 → 42
  01 | T | jmp done(3) →        | "Hi"   |
  ```
  """

  alias Mangle.VM.State

  import Mangle.Describe
  import Mangle.ProgHelper

  @type trace_entry :: %{
          pc: non_neg_integer(),
          instruction: {module(), list()},
          state_before: State.t(),
          state_after: State.t()
        }

  # Conditional jump modules for detecting jump-related formatting
  @conditional_jump_opcodes [
    Mangle.Instructions.JmpOk.opcode(),
    Mangle.Instructions.JmpFail.opcode(),
    Mangle.Instructions.CallOk.opcode(),
    Mangle.Instructions.CallFail.opcode(),
    Mangle.Instructions.Loop.opcode()
  ]

  @doc """
  Formats a trace into a human-readable columnar table.

  Returns an empty string for an empty trace.
  """
  @spec format([trace_entry()], map()) :: String.t()
  def format([], _), do: ""

  def format(traces, labels) when is_list(traces) and is_map(labels) do
    # Build label lookup once, use consistently for widths and rows
    label_lookup = build_reverse_labels(labels)

    # Calculate column widths based on content
    widths = calculate_widths(traces, label_lookup)

    # Build header
    header = format_header(widths)

    separator = format_separator(widths)

    # Build data rows
    rows =
      traces
      |> Enum.map(&format_row(&1, widths, label_lookup))

    [header, separator | rows]
    |> Enum.join("\n")
  end

  # Calculate the width needed for each column
  defp calculate_widths(trace, reverse_labels) do
    # PC width: based on max PC value
    max_pc = trace |> Enum.map(& &1.pc) |> Enum.max(fn -> 0 end)
    pc_width = max(2, String.length(Integer.to_string(max_pc)))

    # Instruction width: find longest instruction string
    instruction_width =
      trace
      |> Enum.map(fn entry ->
        {module, opts} = entry.instruction
        instr = format_instruction(module, opts, reverse_labels)
        jump_ind = format_jump_indicator(module, entry.state_after, opts)
        full_instr = if jump_ind, do: "#{instr} #{jump_ind}", else: instr
        String.length(full_instr)
      end)
      |> Enum.max(fn -> 11 end)
      |> max(11)

    # Word width: find longest word
    word_width =
      trace
      |> Enum.map(fn entry -> String.length(State.to_word(entry.state_after)) + 2 end)
      |> Enum.max(fn -> 4 end)
      |> max(4)

    %{pc: pc_width, instruction: instruction_width, word: word_width}
  end

  defp format_header(widths) do
    pc_col = String.pad_trailing("PC", widths.pc)
    instr_col = String.pad_trailing("Instruction", widths.instruction)
    word_col = String.pad_trailing("Word", widths.word)

    "#{pc_col} | F | #{instr_col} | #{word_col} | Changes"
  end

  defp format_separator(widths) do
    pc_sep = String.duplicate("-", widths.pc)
    instr_sep = String.duplicate("-", widths.instruction)
    word_sep = String.duplicate("-", widths.word)

    "#{pc_sep}-+---+-#{instr_sep}-+-#{word_sep}-+--------"
  end

  defp format_row(entry, widths, label_lookup) do
    %{
      pc: pc,
      instruction: {opcode, args},
      state_before: before,
      state_after: after_state
    } = entry

    # PC column (zero-padded)
    pc_str = pc |> Integer.to_string() |> String.pad_leading(widths.pc, "0")

    # Flag column (T or F)
    flag_str = if after_state.vm_flag, do: "T", else: "F"

    # Instruction column with jump indicator
    instr = format_instruction(opcode, args, label_lookup)
    jump_ind = format_jump_indicator(opcode, after_state, args)
    full_instr = if jump_ind, do: "#{instr} #{jump_ind}", else: instr
    instr_str = String.pad_trailing(full_instr, widths.instruction)

    # Word column
    word = State.to_word(after_state)
    word_str = "\"#{word}\"" |> String.pad_trailing(widths.word)

    # Changes column
    changes = collect_changes(before, after_state)
    changes_str = Enum.join(changes, ", ")

    "#{pc_str} | #{flag_str} | #{instr_str} | #{word_str} | #{changes_str}"
  end

  # Build a reverse map from PC values to label names
  defp build_reverse_labels(labels) when is_map(labels) do
    for {name, pc} <- labels, into: %{}, do: {pc, name}
  end

  defp build_reverse_labels(_), do: %{}

  # Format jump taken/not-taken indicator
  defp format_jump_indicator(opcode, after_state, args) do
    cond do
      # Unconditional jump - always taken
      opcode == Mangle.Instructions.Jmp.opcode() ->
        "→"

      # Conditional jump - check if taken by comparing PC
      # Jump instructions set pc = target - 1 (runner adds 1 after), so we check pc + 1 == target
      opcode in @conditional_jump_opcodes ->
        target = extract_jump_target(args)

        if target && after_state.pc + 1 == target do
          "→"
        else
          "·"
        end

      # Not a jump instruction
      true ->
        nil
    end
  end

  # Extract the jump target from instruction args
  # Jump instructions store target as first arg: [{:integer, target_pc}]
  defp extract_jump_target([{:integer, target} | _]), do: target
  defp extract_jump_target(_), do: nil

  # Format instruction with its arguments
  defp format_instruction(opcode, args, reverse_labels) do
    opcode_str = Atom.to_string(opcode)
    args_str = format_args(args, opcode, reverse_labels)

    if args_str == "" do
      opcode_str
    else
      "#{opcode_str} #{args_str}"
    end
  end

  # Format instruction arguments - args is a plain list of values
  defp format_args(args, opcode, reverse_labels) do
    args
    |> Enum.with_index()
    |> Enum.map(fn {arg, idx} -> format_arg(arg, opcode, idx, reverse_labels) end)
    |> Enum.reject(&is_nil/1)
    |> Enum.join(", ")
  end

  # Register formatting - handles {:register, type, idx} format
  defp format_arg({:register, :index, :cursor}, _opcode, _idx, _reverse_labels), do: "c"
  defp format_arg({:register, :index, :rand}, _opcode, _idx, _reverse_labels), do: "r"
  defp format_arg({:register, :index, n}, _opcode, _idx, _reverse_labels), do: "i#{n}"
  defp format_arg({:register, :string, :word}, _opcode, _idx, _reverse_labels), do: "w"
  defp format_arg({:register, :string, :in}, _opcode, _idx, _reverse_labels), do: "in"
  defp format_arg({:register, :string, n}, _opcode, _idx, _reverse_labels), do: "s#{n}"
  defp format_arg({:register, :table, n}, _opcode, _idx, _reverse_labels), do: "t#{n}"
  defp format_arg({:register, :flag, n}, _opcode, _idx, _reverse_labels), do: "f#{n}"
  defp format_arg({:register, :match, n}, _opcode, _idx, _reverse_labels), do: "m#{n}"

  # Integer values - only format as target for jump instructions
  defp format_arg({:integer, val}, opcode, _idx, reverse_labels)
       when opcode in [:jmp, :jmp_ok, :jmp_fail, :call, :call_ok, :call_fail, :loop] do
    format_target(val, reverse_labels)
  end

  defp format_arg({:integer, val}, _opcode, _idx, _reverse_labels), do: Integer.to_string(val)

  # String values
  defp format_arg({:string, s}, _opcode, _idx, _reverse_labels) when is_list(s),
    do: "\"#{List.to_string(s)}\""

  defp format_arg({:string, s}, _opcode, _idx, _reverse_labels) when is_binary(s),
    do: "\"#{s}\""

  # Character values
  defp format_arg({:char, c}, _opcode, _idx, _reverse_labels), do: "'#{<<c::utf8>>}'"

  # Property access
  defp format_arg({:prop, reg, prop}, _opcode, _idx, reverse_labels) do
    reg_name = format_arg(reg, nil, 0, reverse_labels)
    "#{reg_name}.#{prop}"
  end

  # Frequency maps
  defp format_arg({:freq_map, _}, _opcode, _idx, _reverse_labels), do: "{...}"

  # Identifier/label references
  defp format_arg({:identifier, name}, _opcode, _idx, _reverse_labels), do: name
  defp format_arg({:label, name}, _opcode, _idx, _reverse_labels), do: name

  # Wildcard
  defp format_arg(:wildcard, _opcode, _idx, _reverse_labels), do: "?"

  # Boolean literals
  defp format_arg(true, _opcode, _idx, _reverse_labels), do: "true"
  defp format_arg(false, _opcode, _idx, _reverse_labels), do: "false"

  # Catch-all for unhandled
  defp format_arg(val, _opcode, _idx, _reverse_labels) when is_atom(val), do: Atom.to_string(val)
  defp format_arg(_, _opcode, _idx, _reverse_labels), do: nil

  # Format jump target with optional label name
  defp format_target(pc, reverse_labels) when is_integer(pc) do
    case Map.get(reverse_labels, pc) do
      nil -> Integer.to_string(pc)
      label_name -> "#{label_name}(#{pc})"
    end
  end

  defp format_target(val, _reverse_labels), do: format_value(val)

  defp format_value(val) when is_integer(val), do: Integer.to_string(val)
  defp format_value(val) when is_atom(val), do: Atom.to_string(val)
  defp format_value({:char, c}), do: "'#{<<c::utf8>>}'"
  defp format_value({:label, name}), do: name
  defp format_value({:freq_map, _}), do: "{...}"
  defp format_value({:prop, reg, prop}), do: "#{reg}.#{prop}"
  defp format_value({:string, s}), do: "\"#{s}\""
  defp format_value({:string_register, reg}), do: Atom.to_string(reg)
  defp format_value({:reg, reg}), do: Atom.to_string(reg)
  defp format_value(val), do: inspect(val)

  # Collect all state changes between before and after
  defp collect_changes(before, after_state) do
    []
    |> maybe_add_register_changes(before, after_state)
    |> maybe_add_flag_change(before, after_state)
    |> maybe_add_boolean_flag_changes(before, after_state)
    |> maybe_add_table_changes(before, after_state)
    |> maybe_add_string_register_changes(before, after_state)
    |> maybe_add_word_change(before, after_state)
    |> Enum.reverse()
  end

  # Check registers i0-i9 & c
  defp maybe_add_register_changes(changes, before, after_state) do
    i_registers = for i <- 0..9, do: i_register(i)
    registers = i_registers ++ [c_register()]

    Enum.reduce(registers, changes, fn reg, acc ->
      {val_before, _} = State.get_register(before, reg)
      {val_after, _} = State.get_register(after_state, reg)

      if val_before != val_after do
        ["#{register_name(reg)}: #{val_before} → #{val_after}" | acc]
      else
        acc
      end
    end)
  end

  # Check if vm_flag changed
  defp maybe_add_flag_change(changes, before, after_state) do
    if before.vm_flag != after_state.vm_flag do
      ["flag: #{before.vm_flag} → #{after_state.vm_flag}" | changes]
    else
      changes
    end
  end

  # Check boolean flags f0-f9 for changes
  defp maybe_add_boolean_flag_changes(changes, before, after_state) do
    flag_registers = for i <- 0..9, do: f_register(i)

    Enum.reduce(flag_registers, changes, fn flag, acc ->
      {val_before, _} = State.get_register(before, flag)
      {val_after, _} = State.get_register(after_state, flag)

      if val_before != val_after do
        ["#{register_name(flag)}: #{val_before} → #{val_after}" | acc]
      else
        acc
      end
    end)
  end

  # Check table registers ta-tz for changes
  defp maybe_add_table_changes(changes, before, after_state) do
    tables = [
      :ta,
      :tb,
      :tc,
      :td,
      :te,
      :tf,
      :tg,
      :th,
      :ti,
      :tj,
      :tk,
      :tl,
      :tm,
      :tn,
      :to,
      :tp,
      :tq,
      :tr,
      :ts,
      :tt,
      :tu,
      :tv,
      :tw,
      :tx,
      :ty,
      :tz
    ]

    Enum.reduce(tables, changes, fn table, acc ->
      val_before = Map.get(before.char_tables, table)
      val_after = Map.get(after_state.char_tables, table)

      if val_before != val_after do
        ["#{table}: #{format_table_value(val_after)}" | acc]
      else
        acc
      end
    end)
  end

  # Check string registers s0-s9 for changes
  defp maybe_add_string_register_changes(changes, before, after_state) do
    string_registers = for i <- 0..9, do: s_register(i)

    Enum.reduce(string_registers, changes, fn reg, acc ->
      {val_before, _} = State.get_register(before, reg)
      {val_after, _} = State.get_register(after_state, reg)

      if val_before != val_after do
        ["#{register_name(reg)}: #{format_string_register_value(val_after)}" | acc]
      else
        acc
      end
    end)
  end

  defp format_string_register_value(chars) when is_list(chars) do
    if chars == [] do
      "\"\""
    else
      str = List.to_string(chars)

      if String.length(str) <= 10 do
        "\"#{str}\""
      else
        "\"#{String.slice(str, 0, 10)}...\" (#{length(chars)} chars)"
      end
    end
  end

  defp format_string_register_value(_), do: "\"\""

  defp format_table_value(nil), do: "nil"

  defp format_table_value(%Mangle.CharTable{chars: chars}) do
    if length(chars) <= 10 do
      "\"#{format_table_chars(chars)}\""
    else
      "#{length(chars)} chars"
    end
  end

  defp format_table_chars(chars) do
    Enum.map_join(chars, "", fn
      c when is_integer(c) -> <<c::utf8>>
      {c1, c2} when is_integer(c1) and is_integer(c2) -> <<c1::utf8, c2::utf8>>
    end)
  end

  # Check if word changed
  defp maybe_add_word_change(changes, before, after_state) do
    word_before = State.to_word(before)
    word_after = State.to_word(after_state)

    if word_before != word_after do
      ["\"#{word_before}\" → \"#{word_after}\"" | changes]
    else
      changes
    end
  end
end
