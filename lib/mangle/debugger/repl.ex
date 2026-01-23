defmodule Mangle.Debugger.Repl do
  import Ergo.Terminals, except: [ws: 0]
  import Ergo.Combinators
  import Ergo.Numeric

  import Mangle.UtilParsers

  def line_range do
    sequence(
      [
        uint(),
        ignore(char(?-)),
        uint()
      ],
      ast: fn [lower, upper] ->
        lower..upper
      end
    )
  end

  def list_command do
    sequence(
      [
        char(?l),
        optional(
          sequence([
            iws(),
            choice([
              char(?*),
              line_range()
            ])
          ])
        )
      ],
      flatten: true,
      ast: fn
        [?l] -> :list
        [?l, ?*] -> {:list, :*}
        [?l, %Range{} = range] -> {:list, range}
      end
    )
  end

  def step_command do
    sequence([
      char(?s)
    ])
    |> replace(:step)
  end

  def step_out_command do
    sequence([
      ignore(literal("so"))
    ])
    |> replace(:step_out)
  end

  def continue_command do
    sequence([
      char(?c)
    ])
    |> replace(:continue)
  end

  def print_register_command do
    sequence(
      [
        ignore(char(?p)),
        optional(
          sequence([
            iws(),
            Mangle.Parser.register()
          ])
        )
      ],
      flatten: true,
      ast: fn
        [] -> :register_list
        [register] -> {:register, register}
      end
    )
  end

  def break_set_command do
    sequence([
      ignore(literal("bp")),
      iws(),
      uint()
    ])
    |> hoist()
    |> transform(fn pc -> {:break_set, pc} end)
  end

  def break_clear_command do
    sequence([
      ignore(literal("bc")),
      iws(),
      uint()
    ])
    |> hoist()
    |> transform(fn pc -> {:break_clear, pc} end)
  end

  def break_list_command do
    sequence([
      ignore(literal("bl"))
    ])
    |> replace(:break_list)
  end

  def break_command do
    choice([
      break_list_command(),
      break_set_command(),
      break_clear_command()
    ])
  end

  def help_command do
    sequence([
      char(?h)
    ])
    |> replace(:help)
  end

  def call_stack_command do
    sequence([
      literal("cs")
    ])
    |> replace(:call_stack)
  end

  def quit_command do
    char(?q) |> replace(:quit)
  end

  def command do
    choice([
      list_command(),
      # Needs to be before step_command
      step_out_command(),
      step_command(),
      # Needs to be before continue_command
      call_stack_command(),
      continue_command(),
      print_register_command(),
      break_command(),
      help_command(),
      quit_command()
    ])
  end

  def line_end do
    sequence([
      iows(),
      optional(newline()),
      eoi()
    ])
  end

  def line do
    sequence([
      iows(),
      command(),
      ignore(line_end())
    ])
    |> hoist()
  end

  def parse(input) do
    case Ergo.parse(line(), input) do
      %{status: :ok, ast: ast} ->
        {:ok, ast}

      %{status: {code, _errors}} when code in [:error, :fatal] ->
        {:error, "Cannot parse input"}
    end
  end
end
