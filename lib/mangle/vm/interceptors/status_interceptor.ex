defmodule Mangle.VM.Interceptors.StatusInterceptor do
  @behaviour Mangle.VM.Interceptor

  alias Mangle.VM.VMContext
  alias Mangle.VM.State

  @impl true
  def option(), do: :status

  @impl true
  def init(%VMContext{} = ctx) do
    ctx
  end

  @impl true
  def completed(%VMContext{prefixes: prefixes, state: %State{exit_code: exit_code}} = ctx) do
    case exit_code do
      0 ->
        %{ctx | prefixes: ["T" | prefixes]}

      _ ->
        %{ctx | prefixes: ["F" | prefixes]}
    end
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
