defmodule Mangle.Parser do
  @moduledoc """
  Parses Mangle program text into executable instruction lists.

  ## Grammar

      program          := block+
      block            := label instruction*
      label            := identifier ":"
      instruction      := opcode (argument ("," argument)*)?
      argument         := string | char_lit | register_access | wildcard | freq_map | integer | identifier
      register_access  := register ("." property)?
      register         := named_register | indexed_register | table_register
      named_register   := "c" | "r" | "w" | "in"
      indexed_register := ("i" | "s" | "f" | "m") digit
      table_register   := "t" letter
      property         := "len" | "li"
      string           := '"' char* '"'
      char_lit         := "'" (escape_seq | letter | "-") "'"
      escape_seq       := "\'"
      freq_map         := "{" freq_entry ("," freq_entry)* "}"
      freq_entry       := grapheme ":" number
      grapheme         := (letter | "-" | "'")+
      wildcard         := "?"
      comment          := "#" text
      identifier       := [a-z_][a-z_0-9]*
      opcode           := [a-z_0-9]+
      integer          := [0-9]+
      digit            := [0-9]
      letter           := [a-z]
      number           := [0-9]+ ("." [0-9]+)?

  ## Example

      source = \"\"\"
      start:
        swap_first_and_last
        jmp done

      done:
        halt
      \"\"\"

      {:ok, %{program: program, labels: labels}} = Mangle.Parser.parse(source)
  """

  alias Mangle.Program
  import Mangle.Describe

  import Ergo.Terminals
  import Ergo.Combinators
  import Ergo.Numeric
  import Ergo.Meta

  alias Ergo.Context

  defmodule Block do
    defstruct label: nil, instructions: nil

    def construct(label, instructions) when is_binary(label) and is_list(instructions) do
      %Block{
        label: label,
        instructions: instructions
      }
    end

    def instruction_count(%Block{instructions: instructions}), do: Enum.count(instructions)
  end

  # Ergo parser error tuples (from Ergo.parse failures)
  @type ergo_error ::
          {:many_less_than_min, {pos_integer(), pos_integer()}, String.t()}
          | {:unexpected_char, {pos_integer(), pos_integer()}, String.t()}
          | {:unknown_opcode, {pos_integer(), pos_integer()}, String.t()}
          | {:invalid_argument, {pos_integer(), pos_integer()}, {String.t(), String.t()}}
          | tuple()

  # Validation errors (from validate_and_resolve)
  @type validation_error ::
          {:missing_start_block, String.t()}
          | {:unknown_opcode, String.t(), pos_integer(), pos_integer()}
          | {:duplicate_label, String.t(), pos_integer(), pos_integer()}
          | {:undefined_label, String.t(), pos_integer(), pos_integer()}
          | {:invalid_arguments, String.t(), String.t(), pos_integer(), pos_integer()}

  @type parse_error :: validation_error() | [ergo_error()]

  @doc """
  Parses a Mangle program source string.

  Returns `{:ok, %{program: [...], labels: %{...}}}` on success,
  or `{:error, error_tuple}` on failure.
  """
  @spec parse(String.t()) :: {:ok, Program.t()} | {:error, parse_error()}
  def parse(source) when is_binary(source) do
    case Ergo.parse(program_parser(), source) do
      %{status: :ok, ast: blocks} ->
        validate_and_resolve(blocks, source)

      %{status: {:error, errors}} ->
        {:error, errors}

      %{status: {:fatal, errors}} ->
        {:error, errors}
    end
  end

  import Mangle.Guards
  import Mangle.UtilParsers

  defp identifier_start_char do
    char([?a..?z, ?_])
  end

  defp identifier_char do
    char([?a..?z, ?_, ?0..?9])
  end

  defp identifier do
    sequence([
      identifier_start_char(),
      many(identifier_char())
    ])
    |> string()
    |> transform(fn id -> {:identifier, id} end)
  end

  # Matches an opcode followed by a word boundary (whitespace, newline, or EOF).
  # This prevents "jmp" from matching as a prefix of "jmp_ok".
  defp opcode(name) when is_atom(name), do: opcode(Atom.to_string(name))

  defp opcode(name) when is_binary(name) do
    sequence([
      literal(name),
      lookahead(choice([iws(), newline(), eoi()]))
    ])
    |> ignore()
  end

  defp opcode(opcodes) when is_list(opcodes) do
    opcodes |> Enum.map(&opcode/1) |> choice()
  end

  defp comment do
    sequence([
      char(?#),
      many(char(-?\n))
    ])
    |> ignore()
  end

  defp line_ending do
    sequence([
      iows(),
      optional(comment()),
      choice([newline() |> ignore(), eoi()])
    ])
    |> ignore()
  end

  defp blank_line do
    sequence([
      iows(),
      choice([comment(), newline() |> ignore()])
    ])
    |> ignore()
  end

  defp skip_blank_lines do
    many(blank_line())
    |> ignore()
  end

  def label_def do
    sequence([
      identifier(),
      ignore(char(?:)),
      line_ending()
    ])
    |> hoist()
    |> transform(fn {:identifier, label} -> label end)
  end

  # Parses a string literal: "content"
  def string_literal do
    sequence([
      char(?"),
      many(char(-?")),
      char(?")
    ])
    |> transform(fn [_, chars, _] -> {:string, chars} end)
  end

  def unicode_char do
    choice([
      # Escape sequence: \'
      sequence([char(?\\), char(?')])
      |> transform(fn [_, c] -> c end),
      # Normal character: letter or hyphen
      char([?a..?z, ?A..?Z, ?', ?-]),
      # Latin-1 Supplement: À-ÿ (U+00C0-U+00FF)
      char(0x00C0..0x00FF),
      # Latin Extended-A: Ā-ſ (U+0100-U+017F)
      char(0x0100..0x017F),
      # Latin Extended-B: Ƀ-ɏ (U+0180-U+024F)
      char(0x0180..0x024F)
    ])
  end

  # Parses a character literal: 'a', 'Z', '-', or '\''
  def char_literal do
    sequence(
      [
        char(?'),
        commit(),
        unicode_char(),
        char(?')
      ],
      err: fn ctx ->
        Context.add_error(
          ctx,
          :unterminated_char_literal,
          "Unterminated character literal - expected closing ' (single quote)"
        )
      end
    )
    |> transform(fn [_, char_code, _] -> {:char, char_code} end)
  end

  # Parses a frequency entry: a:2.93, sh:1.5 (digraphs), or kth:3 (trigraphs)
  # Also supports hyphen (-) and apostrophe (') characters
  # Allows optional whitespace after the colon
  def freq_entry do
    sequence(
      [
        many(unicode_char(), min: 1),
        char(?:),
        commit(),
        iows(),
        choice([
          decimal(),
          uint() |> transform(fn value -> :erlang.float(value) end)
        ])
      ],
      ctx: fn %Context{ast: [chars, _colon, weight]} = ctx ->
        case chars do
          [c] ->
            %{ctx | ast: {c, weight}}

          [c1, c2] ->
            %{ctx | ast: {{c1, c2}, weight}}

          [c1, c2, c3] ->
            %{ctx | ast: {{c1, c2, c3}, weight}}

          chars when length(chars) > 3 ->
            char_str = List.to_string(chars)

            ctx
            |> Context.add_error(
              :invalid_grapheme,
              "Frequency map entry '#{char_str}:' is invalid: only single characters, digraphs (2 chars), or trigraphs (3 chars) are supported"
            )
            |> Context.make_error_fatal()
        end
      end,
      err: fn %{partial_ast: partial} = ctx ->
        # Match the pattern where we have chars followed by colon at the end
        # This handles cases like [other_stuff..., ~c"b", 58, nil]
        case Enum.reverse(partial) do
          [nil | rest] ->
            # Strip trailing nils and try again
            case Enum.drop_while(rest, &is_nil/1) do
              [58, chars | _] when is_list(chars) and chars != [] ->
                char_str = List.to_string(chars)

                Context.add_error(
                  ctx,
                  :missing_value,
                  "Missing numeric value in frequency map entry '#{char_str}:' (expected number after ':')"
                )

              _ ->
                ctx
            end

          [58, chars | _] when is_list(chars) and chars != [] ->
            char_str = List.to_string(chars)

            Context.add_error(
              ctx,
              :missing_value,
              "Missing numeric value in frequency map entry '#{char_str}:' (expected number after ':')"
            )

          _ ->
            ctx
        end
      end
    )
  end

  # Parses comma-separated frequency entries after the first
  def freq_comma_and_entry do
    sequence([
      iows(),
      char(?,),
      iows(),
      freq_entry()
    ])
    |> transform(fn [_, entry] -> entry end)
  end

  # Parses a frequency map: {a:2.93, e:4.54}
  def frequency_map do
    sequence([
      char(?{),
      iows(),
      freq_entry(),
      many(freq_comma_and_entry()),
      iows(),
      char(?})
    ])
    |> transform(fn [_, first, rest, _] ->
      entries = [first | rest]
      {:freq_map, Map.new(entries)}
    end)
  end

  def wildcard do
    char(??)
    |> transform(fn _ -> :wildcard end)
  end

  ## Registers

  def numeric_index do
    digit() |> transform(fn digit_code -> digit_code - ?0 end)
  end

  def char_index(char) do
    char(char) |> transform(fn letter_code -> List.to_atom([letter_code]) end)
  end

  def index_register do
    sequence(
      [
        char_index(?i),
        numeric_index()
      ],
      ast: fn [_, index] -> {:register, :index, index} end
    )
  end

  def string_register do
    sequence(
      [
        char(?s),
        numeric_index()
      ],
      ast: fn [_, index] -> {:register, :string, index} end
    )
  end

  def flag_register do
    sequence(
      [
        char(?f),
        numeric_index()
      ],
      ast: fn [_, index] -> {:register, :flag, index} end
    )
  end

  def match_register do
    sequence(
      [
        char(?m),
        numeric_index()
      ],
      ast: fn [_, index] -> {:register, :match, index} end
    )
  end

  def indexed_register do
    choice([
      index_register(),
      string_register(),
      flag_register(),
      match_register()
    ])
  end

  def cursor_register do
    char(?c) |> replace({:register, :index, :cursor})
  end

  def rand_register do
    char(?r) |> replace({:register, :index, :rand})
  end

  def word_register do
    char(?w) |> replace({:register, :string, :word})
  end

  def in_register do
    literal("in") |> replace({:register, :string, :in})
  end

  def condition_flag_register do
    literal("cf") |> replace({:register, :flag, :condition})
  end

  def named_register do
    choice([
      condition_flag_register(),
      cursor_register(),
      match_register(),
      rand_register(),
      word_register(),
      in_register()
    ])
  end

  def table_register do
    sequence(
      [
        char(?t),
        alpha()
      ],
      ast: fn [_, index] -> {:register, :table, List.to_atom([index])} end
    )
  end

  def register do
    choice([
      named_register(),
      indexed_register(),
      table_register()
    ])
  end

  def register_property do
    sequence(
      [
        char(?.),
        choice([
          literal("len") |> replace(:len),
          literal("li") |> replace(:li)
        ])
      ],
      ast: fn [_, prop] -> {:prop, prop} end
    )
  end

  def register_access do
    sequence(
      [
        register(),
        optional(register_property())
      ],
      ast: fn
        [register] -> register
        [register, {:prop, p}] -> {:prop, register, p}
      end
    )
  end

  ## Arguments

  def integer_value do
    sequence(
      [
        optional(char(?-)),
        uint()
      ],
      label: "integer_value",
      ast: fn
        [?-, n] -> {:integer, -1 * n}
        [n] -> {:integer, n}
      end
    )
  end

  def boolean_value do
    choice(
      [
        literal("true") |> transform(fn _ -> {:boolean, true} end),
        literal("false") |> transform(fn _ -> {:boolean, false} end)
      ],
      label: "boolean-value"
    )
  end

  def argument do
    choice(
      [
        integer_value(),
        boolean_value(),
        char_literal(),
        string_literal(),
        register_access(),
        identifier(),
        wildcard(),
        frequency_map()
      ],
      label: "argument"
    )
  end

  def jmp_target do
    choice([
      identifier(),
      argument()
    ])
  end

  defp arg_separator do
    ignore(
      sequence([
        iows(),
        comma(),
        iows()
      ])
    )
  end

  ## Instructions

  def add_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Add.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_register(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Add.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Add.opcode(), args)
      end
    )
  end

  def and_ins do
    sequence(
      [
        opcode(Mangle.Instructions.And.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [flag1, flag2] = args} = ctx
        when is_flag_register(flag1) and is_flag_register(flag2) ->
          %{ctx | ast: {Mangle.Instructions.And.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Add.opcode(), args)
      end
    )
  end

  def call_fail_ins do
    sequence(
      [
        opcode(Mangle.Instructions.CallFail.opcode()),
        commit(),
        optional(
          sequence([
            iws(),
            jmp_target()
          ])
          |> hoist()
        )
      ],
      ctx: fn
        %Context{ast: [target] = args} = ctx when is_identifier(target) ->
          %{ctx | ast: {Mangle.Instructions.CallFail.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.CallFail.opcode(), args)
      end
    )
  end

  def call_ok_ins do
    sequence(
      [
        opcode(Mangle.Instructions.CallOk.opcode()),
        commit(),
        optional(
          sequence([
            iws(),
            jmp_target()
          ])
          |> hoist()
        )
      ],
      ctx: fn
        %Context{ast: [target] = args} = ctx when is_identifier(target) ->
          %{ctx | ast: {Mangle.Instructions.CallOk.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, "call_ok", args)
      end
    )
  end

  def call_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Call.opcode()),
        commit(),
        optional(
          sequence([
            iws(),
            jmp_target()
          ])
          |> hoist()
        )
      ],
      ctx: fn
        %Context{ast: [target] = args} = ctx when is_identifier(target) ->
          %{ctx | ast: {Mangle.Instructions.Call.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, "call", args)
      end
    )
  end

  def comment_ins do
    sequence([
      opcode(Mangle.Instructions.Comment.opcode()),
      commit(),
      iws(),
      string_literal()
    ])
    |> transform(fn [message] -> {Mangle.Instructions.Comment.opcode(), [message]} end)
  end

  def copy_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Copy.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [source, index, count, target] = args} = ctx
        when is_string_source(source) and is_index_value(index) and is_index_value(count) and
               is_string_register(target) ->
          %{ctx | ast: {Mangle.Instructions.Copy.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Copy.opcode(), args)
      end
    )
  end

  def dec_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Dec.opcode()),
        commit(),
        iws(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg] = args} = ctx when is_index_register(arg) ->
          %{ctx | ast: {Mangle.Instructions.Dec.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Dec.opcode(), args)
      end
    )
  end

  def delete_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Delete.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        optional(
          sequence([
            arg_separator(),
            argument()
          ])
          |> hoist()
        )
      ],
      ctx: fn
        %Context{ast: [target, index]} = ctx
        when is_string_target(target) and is_index_value(index) ->
          %{ctx | ast: {Mangle.Instructions.Delete.opcode(), [target, index, {:integer, 1}]}}

        %Context{ast: [target, index, count]} = ctx
        when is_string_target(target) and is_index_value(index) and is_index_value(count) ->
          %{ctx | ast: {Mangle.Instructions.Delete.opcode(), [target, index, count]}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Delete.opcode(), args)
      end
    )
  end

  def div_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Div.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_register(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Div.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Div.opcode(), args)
      end
    )
  end

  def dup_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Dup.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2, arg3] = args} = ctx
        when is_string_target(arg1) and is_index_value(arg2) and is_index_value(arg3) ->
          %{ctx | ast: {Mangle.Instructions.Dup.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Dup.opcode(), args)
      end
    )
  end

  def eq_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Eq.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_string_register(arg1) and is_string_source(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Eq.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_register(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Eq.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Eq.opcode(), args)
      end
    )
  end

  def gt_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Gt.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_string_source(arg1) and is_string_source(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Gt.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_value(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Gt.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Gt.opcode(), args)
      end
    )
  end

  def gte_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Gte.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_string_source(arg1) and is_string_source(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Gte.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_value(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Gte.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Gte.opcode(), args)
      end
    )
  end

  def halt_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Halt.opcode()),
        commit(),
        optional(
          sequence([
            iws(),
            argument()
          ])
          |> hoist()
        )
      ],
      ctx: fn
        %Context{ast: []} = ctx ->
          %{ctx | ast: {Mangle.Instructions.Halt.opcode(), [{:integer, 0}]}}

        %Context{ast: [arg] = args} = ctx when is_index_value(arg) ->
          %{ctx | ast: {Mangle.Instructions.Halt.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Halt.opcode(), args)
      end
    )
  end

  def inc_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Inc.opcode()),
        commit(),
        iws(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg] = args} = ctx when is_index_register(arg) ->
          %{ctx | ast: {Mangle.Instructions.Inc.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Inc.opcode(), args)
      end
    )
  end

  def insert_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Insert.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [target, index, source] = args} = ctx
        when is_string_target(target) and is_index_value(index) and
               (is_string_source(source) or is_char_source(source)) ->
          %{ctx | ast: {Mangle.Instructions.Insert.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Insert.opcode(), args)
      end
    )
  end

  def jmp_fail_ins do
    sequence(
      [
        opcode(Mangle.Instructions.JmpFail.opcode()),
        commit(),
        iws(),
        jmp_target()
      ],
      ctx: fn
        %Context{ast: [target] = args} = ctx when is_identifier(target) ->
          %{ctx | ast: {Mangle.Instructions.JmpFail.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.JmpFail.opcode(), args)
      end
    )
  end

  def jmp_ok_ins do
    sequence(
      [
        opcode(Mangle.Instructions.JmpOk.opcode()),
        commit(),
        iws(),
        jmp_target()
      ],
      ctx: fn
        %Context{ast: [target] = args} = ctx when is_identifier(target) ->
          %{ctx | ast: {Mangle.Instructions.JmpOk.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.JmpOk.opcode(), args)
      end
    )
  end

  def jmp_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Jmp.opcode()),
        commit(),
        iws(),
        jmp_target()
      ],
      ctx: fn
        %Context{ast: [target] = args} = ctx when is_identifier(target) ->
          %{ctx | ast: {Mangle.Instructions.Jmp.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Jmp.opcode(), args)
      end
    )
  end

  def jmp_table_ins do
    sequence(
      [
        opcode(Mangle.Instructions.JmpTable.opcode()),
        commit(),
        iws(),
        argument(),
        many(
          sequence([
            arg_separator(),
            jmp_target()
          ])
        )
      ],
      ctx: fn
        %Context{ast: [index, targets]} = ctx
        when is_index_value(index) and is_list(targets) ->
          # Flatten targets - each comes wrapped in a single-element list from sequence
          flat_targets = List.flatten(targets)
          %{ctx | ast: {Mangle.Instructions.JmpTable.opcode(), [index, flat_targets]}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.JmpTable.opcode(), args)
      end
    )
  end

  def load_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Load.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, _arg2] = args} = ctx when is_rand_register(arg1) ->
          %{ctx | ast: {Mangle.Instructions.Load.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_register(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Load.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_string_target(arg1) and is_string_source(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Load.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_table_register(arg1) and (is_string_value(arg2) or is_freq_map(arg2)) ->
          %{ctx | ast: {Mangle.Instructions.Load.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_match_register(arg1) and is_string_source(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Load.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_flag_register(arg1) and is_flag_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Load.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Load.opcode(), args)
      end
    )
  end

  def load_char_ins do
    sequence(
      [
        opcode(Mangle.Instructions.LoadChar.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [target, source, index] = args} = ctx
        when is_index_register(target) and is_string_source(source) and is_index_value(index) ->
          %{ctx | ast: {Mangle.Instructions.LoadChar.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.LoadChar.opcode(), args)
      end
    )
  end

  def log_ins do
    sequence([
      opcode(Mangle.Instructions.Log.opcode()),
      commit(),
      iws(),
      argument()
    ])
    |> transform(fn args -> {Mangle.Instructions.Log.opcode(), args} end)
  end

  def loop_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Loop.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        jmp_target()
      ],
      ctx: fn
        %Context{ast: [counter, target]} = ctx
        when is_index_register(counter) and is_identifier(target) ->
          %{ctx | ast: {Mangle.Instructions.Loop.opcode(), [counter, target]}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Loop.opcode(), args)
      end
    )
  end

  def lt_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Lt.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_string_source(arg1) and is_string_source(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Lt.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_value(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Lt.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Lt.opcode(), args)
      end
    )
  end

  def lte_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Lte.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_string_source(arg1) and is_string_source(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Lte.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_value(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Lte.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Lte.opcode(), args)
      end
    )
  end

  def match_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Match.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument(),
        many(
          sequence([
            arg_separator(),
            argument()
          ])
          |> hoist()
        )
      ],
      flatten: true,
      ctx: fn
        %Context{ast: [source, index, match_register, size_register] = args} = ctx
        when is_string_source(source) and is_index_value(index) and
               is_match_register(match_register) and is_index_register(size_register) ->
          %{ctx | ast: {Mangle.Instructions.Match.opcode(), args}}

        %Context{ast: [source, index | patterns] = args} = ctx
        when is_string_source(source) and is_index_value(index) and is_list(patterns) ->
          cond do
            Enum.count(patterns) == 1 and is_string_source(hd(patterns)) ->
              %{ctx | ast: {Mangle.Instructions.Match.opcode(), [source, index, patterns]}}

            Enum.all?(patterns, fn pattern -> is_char_source(pattern) end) ->
              %{ctx | ast: {Mangle.Instructions.Match.opcode(), [source, index, patterns]}}

            true ->
              invalid_arguments(ctx, Mangle.Instructions.Match.opcode(), args)
          end

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Match.opcode(), args)
      end
    )
  end

  def mod_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Mod.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_register(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Mod.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Mod.opcode(), args)
      end
    )
  end

  def move_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Move.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [target, from, to] = args} = ctx
        when is_string_target(target) and is_index_value(from) and is_index_value(to) ->
          %{ctx | ast: {Mangle.Instructions.Move.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Move.opcode(), args)
      end
    )
  end

  def mul_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Mul.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_register(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Mul.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Mul.opcode(), args)
      end
    )
  end

  def neq_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Neq.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_string_source(arg1) and is_string_source(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Neq.opcode(), args}}

        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_value(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Neq.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Neq.opcode(), args)
      end
    )
  end

  def not_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Not.opcode()),
        commit(),
        iws(),
        argument()
      ],
      ctx: fn
        %Context{ast: [flag] = args} = ctx
        when is_flag_register(flag) ->
          %{ctx | ast: {Mangle.Instructions.Not.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Not.opcode(), args)
      end
    )
  end

  def or_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Or.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [flag1, flag2] = args} = ctx
        when is_flag_register(flag1) and is_flag_register(flag2) ->
          %{ctx | ast: {Mangle.Instructions.Or.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Or.opcode(), args)
      end
    )
  end

  def replace_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Replace.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [target, index, source] = args} = ctx
        when is_string_target(target) and is_index_value(index) and is_char_source(source) ->
          %{ctx | ast: {Mangle.Instructions.Replace.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Replace.opcode(), args)
      end
    )
  end

  def ret_ins do
    sequence([
      opcode(Mangle.Instructions.Ret.opcode())
    ])
    |> transform(fn _ -> {Mangle.Instructions.Ret.opcode(), []} end)
  end

  def reverse_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Reverse.opcode()),
        commit(),
        iws(),
        argument(),
        optional(
          sequence([
            arg_separator(),
            argument(),
            arg_separator(),
            argument()
          ])
        )
      ],
      flatten: true,
      ctx: fn
        %Context{ast: [target] = args} = ctx when is_string_target(target) ->
          %{ctx | ast: {Mangle.Instructions.Reverse.opcode(), args}}

        %Context{ast: [target, index, len] = args} = ctx
        when is_string_target(target) and is_index_value(index) and is_index_value(len) ->
          %{ctx | ast: {Mangle.Instructions.Reverse.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Reverse.opcode(), args)
      end
    )
  end

  def rotl_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Rotl.opcode()),
        commit(),
        iws(),
        argument(),
        optional(
          sequence([
            arg_separator(),
            argument()
          ])
        )
      ],
      ctx: fn
        %Context{ast: [target]} = ctx when is_string_target(target) ->
          %{ctx | ast: {Mangle.Instructions.Rotl.opcode(), [target, {:integer, 1}]}}

        %Context{ast: [target, [count]]} = ctx
        when is_string_target(target) and is_index_value(count) ->
          %{ctx | ast: {Mangle.Instructions.Rotl.opcode(), [target, count]}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Rotl.opcode(), args)
      end
    )
  end

  def rotr_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Rotr.opcode()),
        commit(),
        iws(),
        argument(),
        optional(
          sequence([
            arg_separator(),
            argument()
          ])
        )
      ],
      ctx: fn
        %Context{ast: [target]} = ctx when is_string_target(target) ->
          %{ctx | ast: {Mangle.Instructions.Rotr.opcode(), [target, {:integer, 1}]}}

        %Context{ast: [target, [count]]} = ctx
        when is_string_target(target) and is_index_value(count) ->
          %{ctx | ast: {Mangle.Instructions.Rotr.opcode(), [target, count]}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Rotr.opcode(), args)
      end
    )
  end

  def shuffle_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Shuffle.opcode()),
        commit(),
        iws(),
        argument(),
        optional(
          sequence([
            arg_separator(),
            argument(),
            arg_separator(),
            argument()
          ])
        )
      ],
      flatten: true,
      ctx: fn
        %Context{ast: [target] = args} = ctx when is_string_target(target) ->
          %{ctx | ast: {Mangle.Instructions.Shuffle.opcode(), args}}

        %Context{ast: [target, index, len] = args} = ctx
        when is_string_target(target) and is_index_value(index) and is_index_value(len) ->
          %{ctx | ast: {Mangle.Instructions.Shuffle.opcode(), List.flatten(args)}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Shuffle.opcode(), args)
      end
    )
  end

  def sub_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Sub.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [arg1, arg2] = args} = ctx
        when is_index_register(arg1) and is_index_value(arg2) ->
          %{ctx | ast: {Mangle.Instructions.Sub.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Sub.opcode(), args)
      end
    )
  end

  def swap_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Swap.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [target, src_idx, dst_idx] = args} = ctx
        when is_string_target(target) and is_index_value(src_idx) and is_index_value(dst_idx) ->
          %{ctx | ast: {Mangle.Instructions.Swap.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Swap.opcode(), args)
      end
    )
  end

  def testf_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Testf.opcode()),
        commit(),
        iws(),
        argument()
      ],
      ctx: fn
        %Context{ast: [register] = args} = ctx when is_flag_register(register) ->
          %{ctx | ast: {Mangle.Instructions.Testf.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Testf.opcode(), args)
      end
    )
  end

  def xor_ins do
    sequence(
      [
        opcode(Mangle.Instructions.Xor.opcode()),
        commit(),
        iws(),
        argument(),
        arg_separator(),
        argument()
      ],
      ctx: fn
        %Context{ast: [flag1, flag2] = args} = ctx
        when is_flag_register(flag1) and is_flag_register(flag2) ->
          %{ctx | ast: {Mangle.Instructions.Xor.opcode(), args}}

        %Context{ast: args} = ctx ->
          invalid_arguments(ctx, Mangle.Instructions.Xor.opcode(), args)
      end
    )
  end

  def arithmetic_instruction do
    choice([
      add_ins(),
      dec_ins(),
      div_ins(),
      inc_ins(),
      mod_ins(),
      mul_ins(),
      sub_ins()
    ])
  end

  def logic_instruction do
    choice([
      and_ins(),
      or_ins(),
      not_ins(),
      xor_ins()
    ])
  end

  def control_flow_instruction do
    choice([
      call_fail_ins(),
      call_ok_ins(),
      call_ins(),
      halt_ins(),
      jmp_fail_ins(),
      jmp_ok_ins(),
      jmp_ins(),
      jmp_table_ins(),
      loop_ins(),
      ret_ins()
    ])
  end

  def comparison_instruction do
    choice([
      eq_ins(),
      gt_ins(),
      gte_ins(),
      lt_ins(),
      lte_ins(),
      neq_ins()
    ])
  end

  def string_instruction do
    choice(
      [
        copy_ins(),
        delete_ins(),
        dup_ins(),
        insert_ins(),
        load_char_ins(),
        match_ins(),
        move_ins(),
        replace_ins(),
        reverse_ins(),
        rotl_ins(),
        rotr_ins(),
        shuffle_ins(),
        swap_ins()
      ],
      label: "string-instruction"
    )
  end

  def flag_instruction do
    choice([
      testf_ins()
    ])
  end

  def debug_instruction do
    choice(
      [
        comment_ins(),
        log_ins()
      ],
      label: "debug-instruction"
    )
  end

  def instruction do
    choice(
      [
        arithmetic_instruction(),
        control_flow_instruction(),
        comparison_instruction(),
        string_instruction(),
        logic_instruction(),
        flag_instruction(),
        debug_instruction(),
        load_ins(),
        unknown_instruction()
      ],
      label: "instruction"
    )
  end

  defp unknown_instruction do
    sequence(
      [
        identifier(),
        not_lookahead(char(?:))
      ],
      ctx: fn
        %Context{ast: [{:identifier, name}]} = ctx ->
          ctx
          |> Context.add_error(:unknown_opcode, name)
          |> Context.make_error_fatal()
      end
    )
  end

  defp instruction_line do
    sequence([
      skip_blank_lines(),
      iows(),
      instruction(),
      line_ending()
    ])
    |> hoist()
  end

  def block do
    sequence([
      skip_blank_lines(),
      label_def(),
      many(instruction_line())
    ])
    |> transform(fn [label, instructions] ->
      %Block{label: label, instructions: instructions}
    end)
  end

  defp program_parser do
    sequence([
      skip_blank_lines(),
      many(block(), min: 1),
      skip_blank_lines(),
      eoi()
    ])
    |> transform(fn [blocks] -> blocks end)
  end

  # === Validation and Resolution ===

  defp validate_and_resolve(blocks, source) do
    with {:ok, blocks} <- check_duplicate_labels(blocks),
         {:ok, _} <- check_start_block_exists(blocks),
         {:ok, instructions, labels} <- build_program(blocks),
         {:ok, instructions} <- resolve_labels(instructions, labels, source) do
      {:ok, %Program{instructions: List.to_tuple(instructions), labels: labels}}
    end
  end

  defp check_duplicate_labels(blocks) do
    labels = Enum.map(blocks, & &1.label)
    duplicates = labels -- Enum.uniq(labels)

    case duplicates do
      [] ->
        {:ok, blocks}

      [dup | _] ->
        # Find the second occurrence
        {_first_idx, _} =
          blocks
          |> Enum.with_index()
          |> Enum.find(fn {b, _} -> b.label == dup end)

        # For now just report line 0, col 0 since we don't track position
        {:error, {:duplicate_label, dup, 0, 0}}
    end
  end

  defp check_start_block_exists(blocks) do
    if Enum.any?(blocks, fn b -> b.label == "start" end) do
      {:ok, blocks}
    else
      {:error, {:missing_start_block, "Program must have a 'start:' block"}}
    end
  end

  defp build_program(blocks) do
    {instructions, labels, _pc} =
      Enum.reduce(blocks, {[], %{}, 0}, fn %Block{} = block, {instructions, labels, pc} ->
        {instructions ++ block.instructions, Map.put(labels, block.label, pc),
         pc + Block.instruction_count(block)}
      end)

    {:ok, instructions, labels}
  end

  @targeted_based_opcodes [
    Mangle.Instructions.CallFail.opcode(),
    Mangle.Instructions.CallOk.opcode(),
    Mangle.Instructions.Call.opcode(),
    Mangle.Instructions.JmpFail.opcode(),
    Mangle.Instructions.JmpOk.opcode(),
    Mangle.Instructions.Jmp.opcode(),
    Mangle.Instructions.JmpTable.opcode(),
    Mangle.Instructions.Loop.opcode()
  ]

  # This should iterate through the list of instructions ({opcode, args_list}) checking
  # for instructions that use targets. For those instructions it should rewrite any label
  # {:identifier, label} arg with a corresponding arg {:integer, target_pc}. At the end
  # instructions will all reference their target pcs. If an error occurs the whole thing
  # returns {:error, reason}
  defp resolve_labels(instructions, labels, source) do
    case Enum.reduce_while(instructions, [], fn {opcode, args} = instruction, instructions ->
           if opcode in @targeted_based_opcodes do
             case resolve_args(args, labels, source) do
               {:error, _} = error ->
                 {:halt, error}

               resolved_args ->
                 {:cont, [{opcode, resolved_args} | instructions]}
             end
           else
             {:cont, [instruction | instructions]}
           end
         end) do
      {:error, _} = error ->
        error

      instructions ->
        {:ok, Enum.reverse(instructions)}
    end
  end

  # Resolve labels in an argument list
  defp resolve_args(args, labels, source) do
    Enum.reduce_while(args, [], fn arg, acc ->
      case resolve_arg(arg, labels, source) do
        {:error, _} = error -> {:halt, error}
        resolved -> {:cont, [resolved | acc]}
      end
    end)
    |> case do
      {:error, _} = error -> error
      resolved -> Enum.reverse(resolved)
    end
  end

  # Resolve a single argument - handles identifiers and lists of identifiers
  defp resolve_arg({:identifier, label}, labels, source) do
    case Map.fetch(labels, label) do
      {:ok, target_pc} ->
        {:integer, target_pc}

      :error ->
        {line, col} = find_label_reference(source, label)
        {:error, {:undefined_label, label, line, col}}
    end
  end

  defp resolve_arg(list, labels, source) when is_list(list) do
    # Handle list of arguments (e.g., jmp_table targets)
    resolve_args(list, labels, source)
  end

  defp resolve_arg(arg, _labels, _source), do: arg

  # Find the line and column where a label is referenced (not defined)
  defp find_label_reference(source, label) do
    lines = String.split(source, "\n")

    # Search for the label being used as an argument (not as a label definition)
    result =
      lines
      |> Enum.with_index(1)
      |> Enum.find_value(fn {line, line_num} ->
        # Skip label definitions (lines ending with "label:")
        trimmed = String.trim(line)

        cond do
          # Skip if this is a label definition
          String.ends_with?(trimmed, "#{label}:") ->
            nil

          # Skip comments
          String.starts_with?(trimmed, "#") ->
            nil

          # Look for the label as an argument
          true ->
            case :binary.match(line, label) do
              {col, _} -> {line_num, col + 1}
              :nomatch -> nil
            end
        end
      end)

    result || {0, 0}
  end

  defp invalid_arguments(%Context{} = ctx, instruction, args) do
    ctx
    |> Context.add_error(
      :invalid_argument,
      {instruction, "Got #{describe_arguments(args)}"}
    )
    |> Context.make_error_fatal()
  end

  @doc """
  Formats parser errors into human-readable messages.

  Takes a list of Ergo error tuples and the original source code,
  returns a formatted error message string.
  """
  @spec format_errors(list(), String.t()) :: String.t()
  def format_errors(errors, source) when is_list(errors) do
    lines = String.split(source, "\n")

    errors
    |> Enum.map(&format_single_error(&1, lines))
    |> Enum.join("\n")
  end

  def format_errors(error, source), do: format_errors([error], source)

  defp format_single_error({:many_less_than_min, {line, col}, _message}, lines) do
    line_content = get_line(lines, line)
    # Find what instruction we're in by looking at the start of the trimmed line
    instruction = extract_instruction(line_content)

    # Check if this looks like an instruction without a label (missing start label)
    # This happens when the line starts with an identifier that could be an opcode
    if instruction && !String.contains?(line_content, ":") do
      """
      Error at line #{line}: Program must have a 'start:' label
      #{format_line_display(line, line_content, col)}
      Hint: Mangle programs must begin with a 'start:' label. Add it before your first instruction.
      """
      |> String.trim()
    else
      """
      Error at line #{line}, column #{col}: Missing or incomplete arguments
      #{format_line_display(line, line_content, col)}
      #{suggest_fix_for_instruction(instruction)}
      """
      |> String.trim()
    end
  end

  defp format_single_error({:unexpected_char, {line, col}, message}, lines) do
    line_content = get_line(lines, line)
    instruction = extract_instruction(line_content)

    """
    Error at line #{line}, column #{col}: #{parse_unexpected_char_message(message)}
    #{format_line_display(line, line_content, col)}
    #{suggest_fix_for_instruction(instruction)}
    """
    |> String.trim()
  end

  defp format_single_error({:unknown_opcode, {line, col}, opcode}, lines) do
    line_content = get_line(lines, line)

    """
    Error at line #{line}, column #{col}: Unknown instruction '#{opcode}'
    #{format_line_display(line, line_content, col)}
    """
    |> String.trim()
  end

  defp format_single_error({:invalid_argument, {line, col}, {instruction, reason}}, lines) do
    line_content = get_line(lines, line)

    """
    Error at line #{line}, column #{col}: Invalid arguments for '#{instruction}'
    #{format_line_display(line, line_content, col)}
    #{reason}
    """
    |> String.trim()
  end

  defp format_single_error({:missing_start_block, message}, _lines) do
    "Error: #{message}"
  end

  defp format_single_error({:duplicate_label, label, line, _col}, _lines) do
    "Error at line #{line}: Duplicate label '#{label}'"
  end

  defp format_single_error({:missing_value, {line, col}, message}, lines) do
    line_content = get_line(lines, line)

    """
    Error at line #{line}, column #{col}: #{message}
    #{format_line_display(line, line_content, col)}
    Hint: Each frequency map entry must have a numeric value after the colon, e.g., 'a:1' or 'sh:2.5'
    """
    |> String.trim()
  end

  defp format_single_error({:unterminated_char_literal, {line, col}, message}, lines) do
    line_content = get_line(lines, line)

    """
    Error at line #{line}, column #{col}: #{message}
    #{format_line_display(line, line_content, col)}
    Hint: Character literals must be enclosed in single quotes, e.g., 'a', 'Z', or '\\'' for an escaped quote
    """
    |> String.trim()
  end

  defp format_single_error(error, _lines) do
    "Error: #{inspect(error)}"
  end

  defp get_line(lines, line_num) when line_num > 0 do
    Enum.at(lines, line_num - 1, "")
  end

  defp get_line(_lines, _line_num), do: ""

  defp format_line_display(line_num, line_content, col) do
    # Show the line with a pointer to the error location
    pointer = String.duplicate(" ", max(0, col - 1)) <> "^"

    """
      #{line_num} | #{line_content}
        | #{pointer}
    """
    |> String.trim_trailing()
  end

  defp extract_instruction(line_content) do
    line_content
    |> String.trim()
    |> String.split(~r/\s+/, parts: 2)
    |> List.first()
    |> case do
      nil -> nil
      s -> String.downcase(s)
    end
  end

  defp parse_unexpected_char_message(message) do
    # Parse messages like "Expected: |,| Actual: |\n|"
    case Regex.run(~r/Expected: \|(.+?)\| Actual: \|(.+?)\|/, message) do
      [_, expected, actual] ->
        actual_desc =
          case actual do
            "\n" -> "newline"
            "\r" -> "carriage return"
            "\t" -> "tab"
            " " -> "space"
            other -> "'#{other}'"
          end

        "Expected '#{expected}' but found #{actual_desc}"

      _ ->
        message
    end
  end

  defp suggest_fix_for_instruction(nil), do: ""

  defp suggest_fix_for_instruction(instruction) do
    case instruction do
      "load" ->
        "Hint: 'load' requires two arguments, e.g., 'load i0, 5' or 'load w, in'"

      "swap" ->
        "Hint: 'swap' requires three arguments, e.g., 'swap w, 0, w.li'"

      "insert" ->
        "Hint: 'insert' requires three arguments, e.g., 'insert w, 0, s0'"

      "delete" ->
        "Hint: 'delete' requires two or three arguments, e.g., 'delete w, 0' or 'delete w, 0, 3'"

      "jmp" ->
        "Hint: 'jmp' requires a label, e.g., 'jmp done'"

      "jmp_ok" ->
        "Hint: 'jmp_ok' requires a label, e.g., 'jmp_ok done'"

      "jmp_fail" ->
        "Hint: 'jmp_fail' requires a label, e.g., 'jmp_fail retry'"

      "call" ->
        "Hint: 'call' requires a label, e.g., 'call subroutine'"

      "eq" ->
        "Hint: 'eq' requires two arguments, e.g., 'eq i0, 5'"

      "neq" ->
        "Hint: 'neq' requires two arguments, e.g., 'neq i0, 0'"

      "add" ->
        "Hint: 'add' requires two arguments, e.g., 'add i0, 5'"

      "sub" ->
        "Hint: 'sub' requires two arguments, e.g., 'sub i0, 1'"

      "inc" ->
        "Hint: 'inc' requires a register, e.g., 'inc i0'"

      "dec" ->
        "Hint: 'dec' requires a register, e.g., 'dec i0'"

      _ ->
        ""
    end
  end
end
