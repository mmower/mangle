defmodule Mangle.VM.Interceptors.TraceInterceptor do
  @behaviour Mangle.VM.Interceptor

  alias Mangle.VM.VMContext
  alias Mangle.VM.State
  alias Mangle.Trace

  @impl true
  def option(), do: :trace

  @impl true
  def init(%VMContext{meta: meta} = ctx) do
    %VMContext{ctx | meta: Map.put(meta, {__MODULE__, :traces}, [])}
  end

  @impl true
  def completed(
        %VMContext{program: program, options: options, meta: %{{__MODULE__, :traces} => traces}} =
          ctx
      ) do
    maybe_print_traces(traces, program.labels, options)
    ctx
  end

  @impl true
  def before_execute(%VMContext{state: %State{} = state, meta: %{} = meta} = ctx) do
    %VMContext{ctx | meta: Map.put(meta, {__MODULE__, :state}, state)}
  end

  @impl true
  def after_execute(
        %VMContext{
          meta: %{{__MODULE__, :traces} => traces} = meta
        } = ctx
      ) do
    new_meta =
      meta
      |> Map.put({__MODULE__, :traces}, [new_trace(ctx) | traces])
      |> Map.delete({__MODULE__, :state})

    %{ctx | meta: new_meta}
  end

  def maybe_print_traces(traces, labels, options) do
    if !options[:quiet] do
      Trace.format(traces |> Enum.reverse(), labels)
      |> IO.puts()
    end
  end

  def new_trace(%VMContext{state: %State{} = state, meta: meta, instruction: instruction} = _ctx) do
    state_before = Map.get(meta, {__MODULE__, :state})

    %{
      pc: state_before.pc,
      instruction: instruction,
      state_before: state_before,
      state_after: state
    }
  end
end
