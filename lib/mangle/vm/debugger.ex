defmodule Mangle.VM.Debugger do
  alias Mangle.VM.VMContext
  alias Mangle.VM.State
  alias Mangle.Debugger.Repl
  alias Mangle.Program
  alias Mangle.CharTable

  import Mangle.Describe

  @bp_key {__MODULE__, :break_points}

  def start(%VMContext{} = ctx, bp) do
    IO.puts("Break on #{bp}\n")

    ctx
    |> list_command()
    |> run()
  end

  def run(%VMContext{} = ctx) do
    case Repl.parse(IO.gets("Dbg> ")) do
      {:error, message} ->
        IO.puts("Error> #{message}")
        run(ctx)

      {:ok, :continue} ->
        ctx

      {:ok, :step} ->
        ctx |> step_command()

      {:ok, :step_out} ->
        ctx |> step_out_command()

      {:ok, {:register, register}} ->
        ctx |> register_command(register) |> run()

      {:ok, :register_list} ->
        ctx |> register_list_command() |> run()

      {:ok, :list} ->
        ctx
        |> list_command()
        |> run()

      {:ok, {:list, :*}} ->
        ctx
        |> list_all_command()
        |> run()

      {:ok, {:list, lower..upper//1}} ->
        ctx
        |> list_range_command(lower, upper)
        |> run()

      {:ok, :break_list} ->
        ctx |> break_list_command() |> run()

      {:ok, {:break_set, pc}} ->
        ctx |> break_set_command(pc) |> run()

      {:ok, {:break_clear, pc}} ->
        ctx |> break_clear_command(pc) |> run()

      {:ok, :call_stack} ->
        ctx |> call_stack_command() |> run()

      {:ok, :help} ->
        ctx |> help_command() |> run()

      {:ok, :quit} ->
        System.halt(0)
    end
  end

  def list_all_command(%VMContext{program: %Program{instructions: instructions}} = ctx) do
    list_range_command(ctx, 0, tuple_size(instructions) - 1)
  end

  def list_command(
        %VMContext{program: %Program{instructions: instructions}, state: %{pc: pc}} = ctx
      ) do
    list_range_command(ctx, max(0, pc - 5), min(pc + 5, tuple_size(instructions) - 1))
  end

  def list_range_command(
        %VMContext{program: %Program{instructions: instructions} = program, state: %{pc: pc}} =
          ctx,
        lower_pc,
        upper_pc
      ) do
    %{target_pcs: target_pcs} = get_break_points(ctx)
    pc_to_label = labels_by_pc(program)

    lower_pc = max(0, lower_pc)
    upper_pc = min(upper_pc, tuple_size(instructions) - 1)
    pc_range = lower_pc..upper_pc
    max_digits = pc_range |> Enum.map(&num_digits/1) |> Enum.max()

    Enum.map(pc_range, fn l_pc ->
      if label = Map.get(pc_to_label, l_pc) do
        IO.puts("#{label}:")
      end

      current_pc_indicator = if pc == l_pc, do: "*", else: " "
      bp_indicator = if l_pc in target_pcs, do: "B", else: " "
      pc_str = String.pad_leading(Integer.to_string(l_pc), max_digits - num_digits(l_pc), "0")

      ins_str = elem(instructions, l_pc) |> ins_str
      IO.puts("#{current_pc_indicator} #{bp_indicator} #{pc_str} #{ins_str}")
    end)

    ctx
  end

  def step_command(%VMContext{} = ctx) do
    enable_step_break(ctx)
  end

  def step_out_command(%VMContext{} = ctx) do
    enable_ret_break(ctx)
  end

  def register_command(%VMContext{state: state} = ctx, {:register, :table, index} = register) do
    reg_name = describe_argument(register)

    case State.get_char_table(state, index) do
      {:ok, value} ->
        IO.puts("#{reg_name}>\n#{CharTable.format(value)}")

      _ ->
        IO.puts("Illegal register access")
    end

    ctx
  end

  def register_command(%VMContext{state: state} = ctx, register) do
    reg_name = describe_argument(register)
    {value, _} = State.get_register(state, register)
    IO.puts("#{reg_name}> #{value}")
    ctx
  end

  def register_list_command(%VMContext{} = ctx) do
    IO.puts("in: word input register (read-only)")
    IO.puts("w: word register")
    IO.puts("c: cursor register")
    IO.puts("cf: vm condition flag register (read-only)")
    IO.puts("i0-i9: index registers")
    IO.puts("s0-s9: string registers")
    IO.puts("f0-f9: flag registers")
    IO.puts("m0-m9: match registers")
    IO.puts("ta-tz: table registers")
    ctx
  end

  def call_stack_command(
        %VMContext{
          program: %Program{instructions: instructions} = program,
          state: %{call_stack: call_stack}
        } = ctx
      ) do
    IO.puts("Call Stack")
    IO.puts("----------")

    pc_to_labels = labels_by_pc(program)

    max_digits =
      if Enum.empty?(call_stack), do: 0, else: call_stack |> Enum.map(&num_digits/1) |> Enum.max()

    Enum.each(call_stack, fn pc ->
      if label = Map.get(pc_to_labels, pc) do
        IO.puts("#{label}:")
      end

      pc_str = String.pad_leading(Integer.to_string(pc), max_digits - num_digits(pc), "0")
      ins_str = elem(instructions, pc) |> ins_str
      IO.puts("#{pc_str} - #{ins_str}")
    end)

    ctx
  end

  def break_list_command(
        %VMContext{program: %Program{instructions: instructions} = program} = ctx
      ) do
    %{target_pcs: target_pcs} = get_break_points(ctx)
    pc_to_label = labels_by_pc(program)

    max_digits =
      if Enum.empty?(target_pcs), do: 0, else: target_pcs |> Enum.map(&num_digits/1) |> Enum.max()

    IO.puts("Breakpoints")

    Enum.each(target_pcs, fn pc ->
      if label = Map.get(pc_to_label, pc) do
        IO.puts("#{label}:")
      end

      pc_str = String.pad_leading(Integer.to_string(pc), max_digits - num_digits(pc), "0")
      ins_str = elem(instructions, pc) |> ins_str
      IO.puts("#{pc_str} - #{ins_str}")
    end)

    ctx
  end

  def break_set_command(%VMContext{} = ctx, pc) do
    bp_settings = get_break_points(ctx)
    target_pcs = Map.get(bp_settings, :target_pcs, [])

    if pc in target_pcs do
      ctx
    else
      set_break_points(ctx, Map.put(bp_settings, :target_pcs, [pc | target_pcs]))
    end
  end

  def break_clear_command(%VMContext{} = ctx, pc) do
    bp_settings = get_break_points(ctx)
    target_pcs = Map.get(bp_settings, :target_pcs, [])

    if pc in target_pcs do
      set_break_points(ctx, Map.put(bp_settings, :target_pcs, List.delete(target_pcs, pc)))
    else
      ctx
    end
  end

  def help_command(%VMContext{} = ctx) do
    IO.puts("| Command | Purpose                   |")
    IO.puts("|---------|---------------------------|")
    IO.puts("| l       | list around PC            |")
    IO.puts("| l *     | list entire program       |")
    IO.puts("| l a-b   | list PC from a to b       |")
    IO.puts("| s       | single step               |")
    IO.puts("| so      | step out                  |")
    IO.puts("| c       | continue execution        |")
    IO.puts("| cs      | list call stack           |")
    IO.puts("| p <reg> | display value of register |")
    IO.puts("| bp <pc> | set breakpoint at pc      |")
    IO.puts("| bl      | list breakpoints          |")
    IO.puts("| bc <pc> | clear breakpoint at pc    |")
    ctx
  end

  # Utility functions

  def labels_by_pc(%Program{labels: labels}) do
    Map.new(labels, fn {label, pc} -> {pc, label} end)
  end

  def ins_str({opcode, args}) do
    Atom.to_string(opcode) <> " " <> Enum.map_join(args, ", ", &describe_argument/1)
  end

  def num_digits(n) when is_integer(n) and n != 0 do
    :math.log10(abs(n)) |> floor() |> Kernel.+(1)
  end

  def num_digits(0), do: 1

  def current_opcode(%VMContext{
        program: %Program{instructions: instructions},
        state: %State{pc: pc}
      }) do
    instructions |> elem(pc) |> elem(0)
  end

  # Breakpoint Management

  def step_break?(%VMContext{meta: %{@bp_key => %{step: step_enabled}}}), do: step_enabled
  def step_break?(%VMContext{}), do: false

  def ret_break?(%VMContext{meta: %{@bp_key => %{ret: ret_enabled}}}), do: ret_enabled
  def ret_break?(%VMContext{}), do: false

  def bp_break?(%VMContext{state: %State{pc: pc}} = ctx) do
    with %{target_pcs: target_pcs} <- get_break_points(ctx) do
      pc in target_pcs
    else
      _ -> false
    end
  end

  def enable_step_break(%VMContext{} = ctx) do
    set_step_break(ctx, true)
  end

  def disable_step_break(%VMContext{} = ctx) do
    set_step_break(ctx, false)
  end

  def set_step_break(%VMContext{} = ctx, enabled) when is_boolean(enabled) do
    bp_settings = ctx |> get_break_points() |> Map.put(:step, enabled)
    set_break_points(ctx, bp_settings)
  end

  def enable_ret_break(ctx) do
    set_ret_break(ctx, true)
  end

  def disable_ret_break(ctx) do
    set_ret_break(ctx, false)
  end

  def set_ret_break(%VMContext{} = ctx, enabled) when is_boolean(enabled) do
    bp_settings = ctx |> get_break_points() |> Map.put(:ret, enabled)
    set_break_points(ctx, bp_settings)
  end

  def get_break_points(%VMContext{meta: meta}) do
    Map.get(meta, @bp_key, %{})
  end

  def set_break_points(%VMContext{meta: meta} = ctx, bp_settings) do
    %{ctx | meta: Map.put(meta, @bp_key, bp_settings)}
  end
end
