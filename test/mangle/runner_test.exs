defmodule Mangle.RunnerTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.VM.Runner
  import Mangle.ProgHelper

  # Generator for lowercase ASCII letters
  def lowercase_letter, do: integer(?a, ?z)

  # Generator for a word (non-empty string of letters)
  def word do
    let chars <- non_empty(list(lowercase_letter())) do
      List.to_string(chars)
    end
  end

  # Helper to build a reverse program
  defp reverse_program do
    make_program([
      load_ins(w_register(), s_value("hello")),
      reverse_ins(w_register()),
      halt_ins()
    ])
  end

  describe "run runs program" do
    test "pc advances through program" do
      %{status: :ok, state: state} = Runner.run(reverse_program(), "")
      assert nil == state.error
      {value, _} = State.get_register(state, w_register())
      assert ~c"olleh" == value
    end
  end

  describe "terminates properly" do
    test "instructions after halt are not executed" do
      program =
        make_program([
          load_ins(w_register(), in_register()),
          reverse_ins(w_register()),
          halt_ins(),
          reverse_ins(w_register())
        ])

      %{status: :ok, state: state} = Runner.run(program, "hello")
      # If halt works, we get one reverse (olleh). If not, two reverses returns original.
      assert State.to_word(state) == "olleh"
    end
  end

  describe "run/2 error handling" do
    test "halts when instruction sets error" do
      program =
        make_program([
          load_ins(i_register(0), i_value(10)),
          div_ins(i_register(0), i_value(0)),
          dec_ins(i_register(0))
        ])

      %{status: {:error, :vm_error}, state: state} = Runner.run(program, "hello")
      assert state.error =~ "divide-by-zero"
    end
  end

  describe "iteration" do
    property "loop counts iterations correctly" do
      forall n <- integer(1, 100) do
        program =
          make_program([
            load_ins(i_register(0), i_value(n)),
            gt_ins(i_register(0), i_value(0)),
            jmp_ok_ins(4),
            jmp_ins(7),
            dec_ins(i_register(0)),
            inc_ins(i_register(1)),
            jmp_ins(1),
            halt_ins()
          ])

        %{status: :ok, state: state} = Runner.run(program, "")

        {i0, _} = State.get_register(state, i_register(0))
        {i1, _} = State.get_register(state, i_register(1))

        # i0 counted down to 0, i1 counted up to n
        i0 == 0 and i1 == n
      end
    end
  end

  describe "run/2 with call/ret" do
    test "simple call and return" do
      # Program:
      # 0: load r0, 1
      # 1: call 4      -> push 2, jump to 4
      # 2: load r0, 99 -> return here
      # 3: halt
      # 4: load r1, 42 -> subroutine
      # 5: ret         -> return to 2
      program =
        make_program([
          load_ins(i_register(0), i_value(1)),
          call_ins(4),
          load_ins(i_register(0), i_value(99)),
          halt_ins(),
          load_ins(i_register(1), i_value(42)),
          ret_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      {i0, _} = State.get_register(state, i_register(0))
      {i1, _} = State.get_register(state, i_register(1))

      # r0 was 1, then subroutine ran, then 99 after return
      assert i0 == 99
      # r1 was set in subroutine
      assert i1 == 42
      # Stack should be empty after return
      assert state.call_stack == []
    end

    test "nested calls" do
      # 0: call 3   -> sub1
      # 1: load r0, 99
      # 2: halt
      # 3: call 6   -> sub2 (from sub1)
      # 4: load r1, 88
      # 5: ret      -> return to 1
      # 6: load r2, 77
      # 7: ret      -> return to 4
      program =
        make_program([
          call_ins(3),
          load_ins(i_register(0), i_value(99)),
          halt_ins(),
          call_ins(6),
          load_ins(i_register(1), i_value(88)),
          ret_ins(),
          load_ins(i_register(2), i_value(77)),
          ret_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      {i0, _} = State.get_register(state, i_register(0))
      {i1, _} = State.get_register(state, i_register(1))
      {i2, _} = State.get_register(state, i_register(2))

      assert i0 == 99
      assert i1 == 88
      assert i2 == 77
      assert state.call_stack == []
    end

    test "ret with empty stack sets error" do
      program =
        make_program([
          ret_ins(),
          halt_ins()
        ])

      %{status: {:error, :vm_error}, state: state} = Runner.run(program, "")
      assert state.error == "ret: call stack is empty"
    end

    test "recursive subroutine (countdown)" do
      # Counts down from i0 to 0, incrementing i1 each time
      # start:
      # 0: load i0, 3
      # 1: load i1, 0
      # 2: call count_down (4)
      # 3: halt
      # count_down:
      # 4: eq i0, 0
      # 5: jmp_ok done (9)
      # 6: inc i1
      # 7: dec i0
      # 8: call count_down (4)
      # done:
      # 9: ret
      program =
        make_program([
          load_ins(i_register(0), i_value(3)),
          load_ins(i_register(1), i_value(0)),
          call_ins(4),
          halt_ins(),
          eq_ins(i_register(0), i_value(0)),
          jmp_ok_ins(9),
          inc_ins(i_register(1)),
          dec_ins(i_register(0)),
          call_ins(4),
          ret_ins()
        ])

      %{status: :ok, state: state} = Runner.run(program, "")

      {i0, _} = State.get_register(state, i_register(0))
      {i1, _} = State.get_register(state, i_register(1))

      # Counted down to 0
      assert i0 == 0
      # Incremented 3 times
      assert i1 == 3
      assert state.call_stack == []
      assert state.error == nil
    end

    test "max stack depth exceeded" do
      # Program that calls itself infinitely
      # 0: call 0
      # 1: halt (never reached)
      program =
        make_program([
          call_ins(0),
          halt_ins()
        ])

      %{status: {:error, :vm_error}, state: state} = Runner.run(program, "")

      assert state.error =~ "maximum call depth"
      assert state.error =~ "256"
    end

    test "custom max stack depth" do
      # Program that calls itself infinitely
      program =
        make_program([
          call_ins(0),
          halt_ins()
        ])

      %{status: {:error, :vm_error}, state: state} =
        Runner.run(program, "", [], %{max_stack_depth: 5})

      assert state.error =~ "maximum call depth"
      assert state.error =~ "5"
      # Should have 5 items on stack when it errors
      assert length(state.call_stack) == 5
    end
  end
end
