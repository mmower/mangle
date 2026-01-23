defmodule Mangle.Instructions.DeleteTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.VM.Runner
  import Mangle.ProgHelper

  describe "Test delete instruction" do
    test "delete w, 0" do
      program =
        make_program([
          load_ins(s_register(0), s_value("hello")),
          delete_ins(s_register(0), i_value(1), i_value(1)),
          halt_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {value, _} = State.get_register(state, s_register(0))

      assert ~c"hllo" == value
    end

    test "delete w, w.li, 1" do
      program =
        make_program([
          load_ins(s_register(0), s_value("hello")),
          delete_ins(s_register(0), li_prop(s_register(0)), i_value(1)),
          halt_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {value, _} = State.get_register(state, s_register(0))

      assert ~c"hell" == value
    end

    test "delete w, w.li-2, 2" do
      program =
        make_program([
          load_ins(s_register(0), s_value("hello")),
          load_ins(i_register(0), li_prop(s_register(0))),
          dec_ins(i_register(0)),
          delete_ins(s_register(0), i_register(0), i_value(2)),
          halt_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      assert nil == state.error

      {value, _} = State.get_register(state, s_register(0))

      assert ~c"hel" == value
    end
  end
end
