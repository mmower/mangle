defmodule Mangle.TraceTest do
  use ExUnit.Case

  alias Mangle.Trace
  alias Mangle.VM.State
  alias Mangle.Program
  alias Mangle.VM.Runner
  alias Mangle.VM.Interceptors.TraceInterceptor
  import Mangle.ProgHelper

  def traces(%{meta: %{{TraceInterceptor, :traces} => traces}}) do
    traces
  end

  def trace_run(program, word, raw \\ false) do
    case Runner.run(program, word, [TraceInterceptor], %{quiet: true}) do
      %{status: :ok, state: state} = ctx ->
        traces = ctx |> traces() |> Enum.reverse()
        traces = if raw, do: traces, else: Trace.format(traces, program.labels)
        {:ok, traces, state}

      %{status: {:error, _}, state: state} = ctx ->
        traces = ctx |> traces() |> Enum.reverse()
        traces = if raw, do: traces, else: Trace.format(traces, program.labels)
        {:error, traces, state}
    end
  end

  describe "format/1 - columnar output" do
    test "formats empty trace" do
      result = Trace.format([], %{})
      assert result == ""
    end

    test "includes column headings" do
      source = """
      start:
        load i0, 42
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "")

      # Should have column headings
      assert traces =~ "PC"
      assert traces =~ "F"
      assert traces =~ "Instruction"
      assert traces =~ "Word"
      assert traces =~ "Changes"
    end

    test "zero-pads PC to fit highest value" do
      source = """
      start:
        #{Enum.join(List.duplicate("inc i0", 111), "\t\n")}
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "")

      # PC should be zero-padded (e.g., "00", "01", ... "11")
      assert traces =~ "000"
      assert traces =~ "001"
      assert traces =~ "011"
      assert traces =~ "100"
    end

    test "uses T and F for flag column" do
      source = """
      start:
        load i0, 1
        eq i0, 1
        halt
      """

      # Should use T for true vm_flag
      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "")
      lines = String.split(traces, "\n")

      # Skip header and separator lines
      data_lines = Enum.filter(lines, &(&1 =~ ~r/^\d/))
      assert Enum.any?(data_lines, &(&1 =~ ~r/\| T \|/))
    end

    test "shows F when flag is fail" do
      source = """
      start:
        load i0, 1
        eq i0, 0
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "")
      # After match fails, should show F
      assert traces =~ "| F |"
    end

    test "right-pads instruction column for alignment" do
      source = """
      start:
        load i0, 1
        inc i0
        reverse w
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "hello")

      # final_state = Runner.run(program, state, trace: true)
      # result = Trace.format(final_state.trace)
      lines = String.split(traces, "\n")

      # All data lines should have consistent column widths
      # (same position for the | separators)
      data_lines = Enum.filter(lines, &(&1 =~ ~r/^\d/))

      # Find positions of | in each line - they should be consistent
      pipe_positions =
        data_lines
        |> Enum.map(fn line ->
          line
          |> String.graphemes()
          |> Enum.with_index()
          |> Enum.filter(fn {char, _} -> char == "|" end)
          |> Enum.map(fn {_, idx} -> idx end)
        end)

      # All lines should have same pipe positions
      assert length(Enum.uniq(pipe_positions)) == 1
    end

    test "shows changes in final column" do
      source = """
      start:
        load i0, 42
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "hello")

      # Changes should appear after the word column
      assert traces =~ "i0: 0 → 42"
    end

    test "shows word changes" do
      source = """
      start:
        load w, in
        reverse w
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "hello")
      assert traces =~ "\"hello\" → \"olleh\""
    end
  end

  describe "label display" do
    test "shows label names in jmp instruction" do
      source = """
      start:
        load i0, 1
        jmp done
        inc i1

      done:
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "Hi")

      # Should show "jmp done(3)" instead of just "jmp 3"
      assert traces =~ "jmp done(3)"
    end

    test "shows label names in jmp_fail instruction" do
      source = """
      start:
        neq i0, i0
        jmp_fail end
        inc i0
        inc i0
        inc i0

      end:
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "Hi")

      # Should show "jmp_fail end(5)"
      assert traces =~ "jmp_fail end(5)"
    end

    test "shows label names in jmp_ok instruction" do
      source = """
      start:
        jmp_ok success
        inc i0

      success:
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "Hi")

      # Should show "jmp_ok success(2)"
      assert traces =~ "jmp_ok success(2)"
    end
  end

  describe "jump taken indicator" do
    test "indicates when conditional jump is taken" do
      source = """
      start:
        eq i0, 0
        jmp_ok done
        inc i0

      done:
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "Hi")

      # Should indicate the jump was taken with →
      assert traces =~ "→"
    end

    test "indicates when conditional jump is not taken" do
      source = """
      start:
        eq i0, i0
        jmp_fail done
        inc i0

      done:
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "Hi")

      # eq i0, i0 sets flag to true, jmp_fail should NOT jump
      # Should indicate the jump was NOT taken with ·
      lines = String.split(traces, "\n")
      jmp_fail_line = Enum.find(lines, &(&1 =~ "jmp_fail"))
      assert jmp_fail_line =~ "·", "jmp_fail should show · when not taken, got: #{jmp_fail_line}"
    end

    test "unconditional jump always shows taken indicator" do
      source = """
      start:
        jmp done
        inc i0

      done:
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "")

      # Unconditional jump always taken
      assert traces =~ "→"
    end

    test "jmp_fail shows taken indicator when flag is false" do
      source = """
      start:
        neq i0, i0
        jmp_fail done
        inc i0

      done:
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "Hi")

      # neq i0, i0 sets flag to false, jmp_fail should jump
      # Check that jmp_fail line specifically shows → (taken)
      lines = String.split(traces, "\n")
      jmp_fail_line = Enum.find(lines, &(&1 =~ "jmp_fail"))
      assert jmp_fail_line =~ "→", "jmp_fail should show → when taken, got: #{jmp_fail_line}"
    end

    test "jmp_ok shows not-taken indicator when flag is false" do
      source = """
      start:
        neq i0, i0
        jmp_ok done
        inc i0

      done:
        halt
      """

      {:ok, %Program{} = program} = Mangle.Parser.parse(source)
      {:ok, traces, _} = trace_run(program, "Hi")

      # neq i0, i0 sets flag to false, jmp_ok should NOT jump
      # Check that jmp_ok line specifically shows · (not taken)
      lines = String.split(traces, "\n")
      jmp_ok_line = Enum.find(lines, &(&1 =~ "jmp_ok"))
      assert jmp_ok_line =~ "·", "jmp_ok should show · when not taken, got: #{jmp_ok_line}"
    end
  end

  describe "ensure traces" do
    test "has one entry per executed instruction (including halt)" do
      program =
        make_program([
          load_ins(c_register(), i_value(0)),
          load_ins(i_register(0), len_prop(w_register())),
          dec_ins(i_register(0)),
          halt_ins()
        ])

      {:ok, traces, _} = trace_run(program, "test", true)
      assert length(traces) == 4
    end

    test "have pc, instruction, state_before, state_after" do
      program =
        make_program([
          load_ins(i_register(0), i_value(42)),
          halt_ins()
        ])

      {:ok, traces, _} = trace_run(program, "hi", true)
      assert length(traces) == 2

      # Now includes halt instruction
      assert [load_entry, halt_entry] = traces

      assert load_entry.pc == 0
      opcode = Mangle.Instructions.Load.opcode()
      assert {^opcode, _args} = load_entry.instruction
      assert %State{} = load_entry.state_before
      assert %State{} = load_entry.state_after

      assert halt_entry.pc == 1
      opcode = Mangle.Instructions.Halt.opcode()
      assert {^opcode, _args} = halt_entry.instruction
    end

    test "state_before and state_after reflect instruction execution" do
      program =
        make_program([
          load_ins(i_register(0), i_value(42)),
          halt_ins()
        ])

      {:ok, traces, _} = trace_run(program, "hi", true)
      [entry | _rest] = traces
      {i0_before, _} = State.get_register(entry.state_before, i_register(0))
      {i0_after, _} = State.get_register(entry.state_after, i_register(0))

      assert i0_before == 0
      assert i0_after == 42
    end

    test "captures state through jumps" do
      # Program: load i0, 1; jmp 3; load i0, 99; halt
      # Should execute: load i0, 1 (pc=0); jmp 3 (pc=1); halt (pc=3)
      program =
        make_program([
          load_ins(i_register(0), i_value(1)),
          jmp_ins(3),
          load_ins(i_register(0), i_value(99)),
          halt_ins()
        ])

      {:ok, traces, state} = trace_run(program, "hi", true)

      # 3 instructions traced (load, jmp, halt) - instruction at pc=2 skipped
      assert length(traces) == 3
      assert Enum.map(traces, & &1.pc) == [0, 1, 3]

      # i0 should be 1, not 99
      {i0, _} = State.get_register(state, i_register(0))
      assert 1 == i0
    end

    test "stops on error" do
      program =
        make_program([
          load_ins(i_register(0), i_value(1)),
          div_ins(i_register(0), i_value(0)),
          load_ins(i_register(1), i_value(42)),
          halt_ins()
        ])

      {:error, traces, state} = trace_run(program, "hi", true)

      # Should have 2 entries: load succeeded, div set error
      assert length(traces) == 2
      refute nil == state.error
    end
  end
end
