defmodule Mangle.VM.Interceptors.CompareInterceptor do
  @behaviour Mangle.VM.Interceptor

  alias Mangle.VM.State
  alias Mangle.VM.VMContext

  @impl true
  def option(), do: :compare

  @impl true
  def init(%VMContext{prefixes: prefixes, state: %State{input_word: input_word}} = ctx) do
    %{ctx | prefixes: ["in=#{input_word}" | prefixes]}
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
  def after_execute(%VMContext{} = ctx) do
    ctx
  end
end
