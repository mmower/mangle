defmodule Mangle.VM.Interceptor do
  @moduledoc """
  An Interceptor defines a before_execution and after_execution callback
  that allows the VMContext to be inspected and/or modified before the
  instruction is called or logged after the instruction is executed.
  """
  alias Mangle.VM.VMContext

  @doc """
  Returns an options atom that would be true if this interceptor should be enabled
  """
  @callback option() :: atom()

  @doc """
  Called once before execution.
  """
  @callback init(VMContext.t()) :: VMContext.t()

  @doc """
  Called once after excution is complete.
  """
  @callback completed(VMContext.t()) :: VMContext.t()

  @doc """
  Called before the instruction is executed
  """
  @callback before_execute(VMContext.t()) :: VMContext.t()

  @doc """
  Called after the instruction has been executed
  """
  @callback after_execute(VMContext.t()) :: VMContext.t()
end
