defmodule Mangle.Instructions.SubTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.VM.Runner
  import Mangle.ProgHelper

  describe "Test sub instruction" do
    test "sub i0, v" do
      program =
        make_program([
          load_ins(i_register(0), i_value(42)),
          sub_ins(i_register(0), i_value(5 * 7)),
          halt_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error
      {value, _} = State.get_register(state, i_register(0))
      assert 42 - 5 * 7 == value
    end

    test "sub i1, i0" do
      program =
        make_program([
          load_ins(i_register(1), i_value(42)),
          load_ins(i_register(0), i_value(5 * 7)),
          sub_ins(i_register(1), i_register(0)),
          halt_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error
      {value, _} = State.get_register(state, i_register(1))
      assert 42 - 5 * 7 == value
    end
  end
end
