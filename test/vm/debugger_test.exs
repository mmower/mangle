defmodule Mangle.VM.DebuggerTest do
  use ExUnit.Case, async: true

  alias Mangle.VM.Debugger
  alias Mangle.VM.VMContext
  alias Mangle.VM.State
  alias Mangle.Program

  describe "labels_by_pc/1" do
    test "returns empty map for program with no labels" do
      program = %Program{
        instructions: {{:halt, []}},
        labels: %{}
      }

      assert Debugger.labels_by_pc(program) == %{}
    end

    test "returns reverse mapping from pc to label" do
      program = %Program{
        instructions: {
          {:load, [:w, :in]},
          {:halt, []}
        },
        labels: %{"start" => 0, "end" => 1}
      }

      result = Debugger.labels_by_pc(program)
      assert result == %{0 => "start", 1 => "end"}
    end
  end

  @bp_key {Mangle.VM.Debugger, :break_points}

  defp empty_breakpoints, do: %{@bp_key => %{step: false, target_pcs: []}}

  describe "list_range_command/3 label printing" do
    test "prints label above instruction when pc has associated label" do
      program = %Program{
        instructions: {
          {:load, [{:register, :string, :word}, {:register, :string, :in}]},
          {:halt, []}
        },
        labels: %{"start" => 0}
      }

      state = %State{pc: 0}
      ctx = %VMContext{program: program, state: state, meta: empty_breakpoints()}

      output =
        ExUnit.CaptureIO.capture_io(fn ->
          Debugger.list_range_command(ctx, 0, 1)
        end)

      assert output =~ "start:"
      assert output =~ "0 load"
    end

    test "does not print label when pc has no associated label" do
      program = %Program{
        instructions: {
          {:load, [{:register, :string, :word}, {:register, :string, :in}]},
          {:halt, []}
        },
        labels: %{}
      }

      state = %State{pc: 0}
      ctx = %VMContext{program: program, state: state, meta: empty_breakpoints()}

      output =
        ExUnit.CaptureIO.capture_io(fn ->
          Debugger.list_range_command(ctx, 0, 1)
        end)

      refute output =~ ":"
      assert output =~ "0 load"
    end
  end

  describe "break_list_command/1 label printing" do
    test "prints label above breakpoint instruction when pc has associated label" do
      program = %Program{
        instructions: {
          {:load, [{:register, :string, :word}, {:register, :string, :in}]},
          {:halt, []}
        },
        labels: %{"start" => 0}
      }

      state = %State{pc: 0}

      ctx = %VMContext{
        program: program,
        state: state,
        meta: %{@bp_key => %{step: false, target_pcs: [0]}}
      }

      output =
        ExUnit.CaptureIO.capture_io(fn ->
          Debugger.break_list_command(ctx)
        end)

      assert output =~ "start:"
      assert output =~ "0 - load"
    end
  end
end
