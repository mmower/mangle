defmodule Mangle.VM.Interceptors.DebugInterceptor do
  @behaviour Mangle.VM.Interceptor

  alias Mangle.VM.VMContext
  alias Mangle.VM.Debugger

  @impl true
  def option(), do: :debug

  @doc """
  Initialize to break on PC=0
  """
  @impl true
  def init(%VMContext{} = ctx) do
    Debugger.set_break_points(ctx, %{step: true, ret: false, target_pcs: []})
  end

  @impl true
  def completed(%VMContext{} = ctx) do
    ctx
  end

  @impl true
  def before_execute(%VMContext{} = ctx) do
    cond do
      Debugger.step_break?(ctx) ->
        ctx
        |> Debugger.disable_step_break()
        |> Debugger.start(:step)

      Debugger.ret_break?(ctx) && Debugger.current_opcode(ctx) == :ret ->
        ctx
        |> Debugger.disable_ret_break()
        |> Debugger.enable_step_break()

      Debugger.bp_break?(ctx) ->
        Debugger.start(ctx, :bp)

      true ->
        ctx
    end
  end

  @impl true
  def after_execute(%VMContext{} = ctx) do
    ctx
  end
end
