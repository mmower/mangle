defmodule Mangle.VM.Runner do
  alias Mangle.VM.State
  alias Mangle.Program
  alias Mangle.Instruction
  alias Mangle.VM.VMContext

  def run(%Program{} = program, input_word \\ "", interceptors \\ [], opts \\ %{})
      when is_binary(input_word) and is_list(interceptors) and is_map(opts) do
    initial_state =
      State.from_word(input_word)
      |> apply_state_opts(opts)

    before_interceptors =
      Enum.map(interceptors, fn mod -> fn ctx -> mod.before_execute(ctx) end end)

    after_interceptors =
      interceptors
      |> Enum.reverse()
      |> Enum.map(fn mod -> fn ctx -> mod.after_execute(ctx) end end)

    %VMContext{
      program: program,
      options: opts,
      before_interceptors: before_interceptors,
      after_interceptors: after_interceptors,
      state: initial_state
    }
    |> init_interceptors(interceptors)
    |> execute_instruction()
    |> complete_interceptors(interceptors)
  end

  def apply_state_opts(state, opts) do
    state
    |> apply_init_registers(opts[:init_registers])
    |> apply_max_stack_depth(opts[:max_stack_depth])
  end

  def apply_init_registers(state, nil), do: state

  def apply_init_registers(state, init_registers),
    do: State.apply_register_inits(state, init_registers)

  def apply_max_stack_depth(state, nil), do: state

  def apply_max_stack_depth(state, max_stack_depth),
    do: State.set_max_call_stack_depth(state, max_stack_depth)

  def init_interceptors(%VMContext{} = ctx, interceptors) do
    Enum.reduce(interceptors, ctx, fn interceptor, ctx ->
      interceptor.init(ctx)
    end)
  end

  def complete_interceptors(%VMContext{} = ctx, interceptors) do
    Enum.reduce(interceptors, ctx, fn interceptor, ctx ->
      interceptor.completed(ctx)
    end)
  end

  @doc """
  This is a recursive call that loads & executes instructions until the VM
  halts or receives an error.
  """
  def execute_instruction(%VMContext{state: %State{halted: true}} = ctx) do
    ctx
  end

  def execute_instruction(%VMContext{state: %State{error: error}} = ctx)
      when not is_nil(error) do
    %VMContext{ctx | status: {:error, :vm_error}}
  end

  def execute_instruction(%VMContext{status: {:error, _}} = ctx) do
    ctx
  end

  def execute_instruction(%VMContext{} = ctx) do
    ctx
    |> load_instruction()
    |> run_before_interceptors()
    |> run_instruction()
    |> run_after_interceptors()
    |> next_instruction()
    |> execute_instruction()
  end

  def next_instruction(%VMContext{state: %State{pc: pc} = state} = ctx) do
    %VMContext{ctx | state: Map.put(state, :pc, pc + 1)}
  end

  def load_instruction(%VMContext{program: %Program{} = program, state: %State{pc: pc}} = ctx) do
    case(Program.get_instruction(program, pc)) do
      {:error, _} = error ->
        %{ctx | status: error}

      instruction ->
        # IO.inspect(instruction, label: "PC:#{pc}")
        %{ctx | instruction: instruction}
    end
  end

  def run_before_interceptors(%VMContext{status: {:error, _}} = ctx) do
    ctx
  end

  def run_before_interceptors(%VMContext{before_interceptors: before_interceptors} = ctx) do
    Enum.reduce(before_interceptors, ctx, fn interceptor, ctx ->
      interceptor.(ctx)
    end)
  end

  def run_instruction(%VMContext{status: {:error, _}} = ctx) do
    ctx
  end

  def run_instruction(%VMContext{instruction: instruction, state: state} = ctx) do
    %{ctx | state: Instruction.execute_instruction(instruction, state)}
  end

  def run_after_interceptors(%VMContext{status: {:error, _}} = ctx) do
    ctx
  end

  def run_after_interceptors(%VMContext{after_interceptors: after_interceptors} = ctx) do
    Enum.reduce(after_interceptors, ctx, fn interceptor, ctx ->
      interceptor.(ctx)
    end)
  end
end
