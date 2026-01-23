defmodule Mangle.Instructions.ModTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.VM.Runner
  import Mangle.ProgHelper

  describe "Test mod instruction" do
    test "mod i0, 2" do
      program =
        make_program([
          load_ins(i_register(0), i_value(8)),
          mod_ins(i_register(0), i_value(2)),
          halt_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error
      {value, _} = State.get_register(state, i_register(0))

      assert 0 == value
    end

    test "mod i0, 3" do
      program =
        make_program([
          load_ins(i_register(0), i_value(8)),
          mod_ins(i_register(0), i_value(3)),
          halt_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error
      {value, _} = State.get_register(state, i_register(0))

      assert 2 == value
    end

    test "mod i0, i1" do
      program =
        make_program([
          load_ins(i_register(0), i_value(8)),
          load_ins(i_register(1), i_value(5)),
          mod_ins(i_register(0), i_register(1)),
          halt_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error
      {value, _} = State.get_register(state, i_register(0))

      assert 3 == value
    end

    test "handles divide-by-zero" do
      program =
        make_program([
          load_ins(i_register(0), i_value(8)),
          mod_ins(i_register(0), i_value(0)),
          halt_ins()
        ])

      %{status: {:error, :vm_error}, state: state} = Runner.run(program, "")

      refute is_nil(state.error)
      assert "divide-by-zero" =~ state.error
    end
  end
end
