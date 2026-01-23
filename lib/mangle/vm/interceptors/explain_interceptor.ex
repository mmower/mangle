defmodule Mangle.VM.Interceptors.ExplainInterceptor do
  @behaviour Mangle.VM.Interceptor

  alias Mangle.VM.State
  alias Mangle.VM.VMContext

  @impl true
  def option(), do: :explain

  @impl true
  def init(%VMContext{} = ctx) do
    ctx
  end

  @impl true
  def completed(%VMContext{} = ctx) do
    ctx
  end

  @impl true
  def before_execute(%VMContext{} = ctx) do
    ctx
  end

  @impl true
  def after_execute(%VMContext{state: %State{comment: comment} = state} = ctx) do
    if comment && comment != "" do
      IO.puts("# #{comment}")
    end

    %{ctx | state: %{state | comment: ""}}
  end
end
