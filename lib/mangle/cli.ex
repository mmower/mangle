defmodule Mangle.CLI do
  @moduledoc """
  Command-line interface for running Mangle programs.

  Takes a .mangle program file as an argument and writes transformed words to stdout.

  ## Input Options

  - `--word WORD` - Process a single word
  - `--file PATH` - Read words from a file (one per line)
  - `--n N` - Run program N times with empty input (generative mode)
  - If none specified, reads words from stdin

  ## Other Options

  - `--quiet` - Suppress printing vm_flag for each word
  - `--debug` - Start with the debugger active (requires --word or --file, not stdin)
  - `--trace` - Print execution trace for each word
  - `--explain` - Print results with comments
  - `--compare` - Show original -> result format in output
  - `--ignore-empty` - Skip empty words
  - `--stack-depth N` - Set maximum call stack depth

  ## Register Initialization

  Pre-initialize VM registers before program execution:

  - `-i0` through `-i9` - Set integer register to a value (e.g., `-i0 42`)
  - `-s0` through `-s9` - Set string register to a value (e.g., `-s0 "hello"`)
  - `-f0` through `-f9` - Set flag register to boolean (e.g., `-f0 true`, `-f1 f`)
    Accepts: `true`, `false`, `t`, `f`

  Example:
      mangle --word hello my_program.mangle
      mangle --file words.txt my_program.mangle
      mangle -i0 5 -s1 "prefix" --word test my_program.mangle
  """

  alias Mangle.Parser
  alias Mangle.VM.State
  alias Mangle.Program
  alias Mangle.VM.Runner

  @default_stack_depth 256

  @doc """
  Entry point for escript.
  """
  @spec main(list()) :: no_return()
  def main(args) do
    run(args)
    System.halt(0)
  end

  @doc """
  Entry point for Burrito
  """
  @spec start(term(), term()) :: no_return()
  def start(_, _) do
    run(Burrito.Util.Args.get_arguments())
    System.halt(0)
  end

  @doc """
  Parses command-line arguments.

  Returns `{:ok, program_path, opts}` or `{:error, reason}`.

  Supports register initialization arguments:
  - `-i0` through `-i9` with integer values
  - `-s0` through `-s9` with string values
  - `-f0` through `-f9` with boolean values (true/false/t/f)
  """
  @spec parse_args([String.t()]) :: {:ok, String.t(), keyword()} | {:error, term()}
  def parse_args(args) do
    {register_opts, remaining_args} = extract_register_args(args)

    {opts, rest, _invalid} =
      OptionParser.parse(remaining_args,
        strict: [
          quiet: :boolean,
          status: :boolean,
          debug: :boolean,
          trace: :boolean,
          explain: :boolean,
          compare: :boolean,
          ignore_empty: :boolean,
          stack_depth: :integer,
          n: :integer,
          word: :string,
          file: :string
        ]
      )

    opts =
      if register_opts != [],
        do: Keyword.put(opts, :init_registers, register_opts),
        else: opts

    case rest do
      [program_path | _] -> {:ok, program_path, opts}
      [] -> {:error, :no_program_file}
    end
  end

  # Extract register initialization arguments before passing to OptionParser
  defp extract_register_args(args), do: extract_register_args(args, [], [])

  defp extract_register_args([], reg_opts, remaining) do
    {Enum.reverse(reg_opts), Enum.reverse(remaining)}
  end

  defp extract_register_args(["-i" <> idx | args], reg_opts, remaining) do
    case parse_int_reg(idx, args) do
      {:ok, opt, rest} -> extract_register_args(rest, [opt | reg_opts], remaining)
      :error -> extract_register_args(args, reg_opts, ["-i" <> idx | remaining])
    end
  end

  defp extract_register_args(["-s" <> idx | args], reg_opts, remaining) do
    case parse_str_reg(idx, args) do
      {:ok, opt, rest} -> extract_register_args(rest, [opt | reg_opts], remaining)
      :error -> extract_register_args(args, reg_opts, ["-s" <> idx | remaining])
    end
  end

  defp extract_register_args(["-f" <> idx | args], reg_opts, remaining) do
    case parse_flag_reg(idx, args) do
      {:ok, opt, rest} -> extract_register_args(rest, [opt | reg_opts], remaining)
      :error -> extract_register_args(args, reg_opts, ["-f" <> idx | remaining])
    end
  end

  defp extract_register_args([arg | args], reg_opts, remaining) do
    extract_register_args(args, reg_opts, [arg | remaining])
  end

  defp parse_int_reg(idx_str, [value_str | rest]) do
    with {idx, ""} <- Integer.parse(idx_str),
         true <- idx >= 0 and idx <= 9,
         {value, ""} <- Integer.parse(value_str) do
      {:ok, {:integer, idx, value}, rest}
    else
      _ -> :error
    end
  end

  defp parse_int_reg(_, []), do: :error

  defp parse_str_reg(idx_str, [value_str | rest]) do
    with {idx, ""} <- Integer.parse(idx_str),
         true <- idx >= 0 and idx <= 9 do
      {:ok, {:string, idx, String.to_charlist(value_str)}, rest}
    else
      _ -> :error
    end
  end

  defp parse_str_reg(_, []), do: :error

  defp parse_flag_reg(idx_str, [value_str | rest]) do
    with {idx, ""} <- Integer.parse(idx_str),
         true <- idx >= 0 and idx <= 9,
         {:ok, bool} <- parse_bool(value_str) do
      {:ok, {:flag, idx, bool}, rest}
    else
      _ -> :error
    end
  end

  defp parse_flag_reg(_, []), do: :error

  defp parse_bool("true"), do: {:ok, true}
  defp parse_bool("t"), do: {:ok, true}
  defp parse_bool("false"), do: {:ok, false}
  defp parse_bool("f"), do: {:ok, false}
  defp parse_bool(_), do: :error

  @doc """
  Runs the CLI with the given arguments.

  Returns `:ok` on success or `{:error, reason}` on failure.
  """
  @spec run([String.t()]) :: :ok | {:error, term()}
  def run(args) do
    with {:ok, program_path, cli_opts} <- parse_args(args),
         {:ok, source} <- read_program_file(program_path),
         {:ok, %Program{} = program} <- parse_program(source) do
      opts = %{
        max_stack_depth: Keyword.get(cli_opts, :stack_depth, @default_stack_depth),
        init_registers: Keyword.get(cli_opts, :init_registers),
        status: Keyword.get(cli_opts, :status, false),
        quiet: Keyword.get(cli_opts, :quiet, false),
        debug: Keyword.get(cli_opts, :debug, false),
        trace: Keyword.get(cli_opts, :trace, false),
        explain: Keyword.get(cli_opts, :explain, false),
        compare: Keyword.get(cli_opts, :compare, false)
      }

      interceptors = generate_interceptors(opts)
      input_words = get_input_words(cli_opts)
      results = process_words(program, input_words, interceptors, opts)

      Enum.each(results, fn result ->
        IO.puts(format_result(result))
      end)
    else
      {:error, reason} ->
        IO.puts(:stderr, format_error(reason))
        {:error, reason}
    end
  end

  def process_words(program, words, interceptors \\ [], opts \\ %{}) do
    Enum.map(words, fn word ->
      case Runner.run(program, word, interceptors, opts) do
        %{status: :ok, state: state, suffixes: suffixes, prefixes: prefixes} ->
          {:ok, {prefixes, State.to_word(state), suffixes}}

        %{
          status: {:error, reason},
          state: %State{input_word: input_word, error: detail}
        } ->
          {:error, {reason, detail, input_word}}
      end
    end)
  end

  @doc """
  """
  def format_result({:ok, {prefixes, word, suffixes}}) do
    prefix = if Enum.empty?(prefixes), do: "", else: Enum.map_join(prefixes, " ", &"#{&1}") <> " "
    suffix = if Enum.empty?(suffixes), do: "", else: " " <> Enum.map_join(suffixes, " ", &"#{&1}")
    prefix <> word <> suffix
  end

  def format_result({:error, {reason, detail, word}}) do
    ~s|E "#{word}" #{reason} #{detail}|
  end

  def generate_interceptors(%{} = opts) do
    [
      Mangle.VM.Interceptors.StatusInterceptor,
      Mangle.VM.Interceptors.CompareInterceptor,
      Mangle.VM.Interceptors.ExplainInterceptor,
      Mangle.VM.Interceptors.TraceInterceptor,
      Mangle.VM.Interceptors.DebugInterceptor
    ]
    |> Enum.map(fn interceptor ->
      case Map.get(opts, interceptor.option(), false) do
        false -> nil
        true -> interceptor
      end
    end)
    |> Enum.filter(fn
      nil -> false
      _ -> true
    end)
  end

  @doc """
  Formats an error reason into a human-readable message.
  """
  @spec format_error(term()) :: String.t()
  def format_error(:no_program_file) do
    "Usage: mangle [--word WORD | --file PATH | --n N] [options] <program.mangle>\n" <>
      "  Input: --word WORD, --file PATH, --n N, or stdin\n" <>
      "  Options: --trace, --explain, --compare, --ignore-empty, --quiet, --debug, --stack-depth N\n" <>
      "  Registers: -i0..-i9 <int>, -s0..-s9 <string>, -f0..-f9 true|false"
  end

  def format_error({:file_not_found, path}) do
    "Error: File not found: #{path}"
  end

  def format_error({:parse_error, reason}) do
    "Parse error: #{reason}"
  end

  def format_error({:read_error, reason}) do
    "Error reading file: #{inspect(reason)}"
  end

  def format_error({:vm_error, reason}) do
    "VM error: #{reason}"
  end

  def format_error({:undefined_label, label, line, col, source}) do
    lines = String.split(source, "\n")
    line_content = Enum.at(lines, line - 1, "")

    """
    Error at line #{line}, column #{col}: Undefined label '#{label}'
    #{format_line_display(line, line_content, col)}
    """
    |> String.trim()
  end

  defp format_line_display(line_num, line_content, col) do
    pointer_padding = String.duplicate(" ", max(col - 1, 0))

    """
        #{line_num} | #{line_content}
          | #{pointer_padding}^
    """
    |> String.trim_trailing()
  end

  # Private functions

  defp read_program_file(path) do
    case File.read(path) do
      {:ok, content} ->
        {:ok, content}

      {:error, :enoent} ->
        {:error, {:file_not_found, path}}

      {:error, reason} ->
        {:error, {:read_error, reason}}
    end
  end

  defp parse_program(source) do
    case Parser.parse(source) do
      {:ok, %Program{} = program} ->
        {:ok, program}

      {:error, {:missing_start_block, msg}} ->
        {:error, {:parse_error, msg}}

      {:error, {:undefined_label, label, line, col}} ->
        {:error, {:undefined_label, label, line, col, source}}

      {:error, {type, msg, _line, _col}} ->
        {:error, {:parse_error, "#{type}: #{msg}"}}

      {:error, errors} when is_list(errors) ->
        formatted = Parser.format_errors(errors, source)
        {:error, {:parse_error, formatted}}

      {:error, reason} ->
        {:error, {:parse_error, inspect(reason)}}
    end
  end

  defp get_input_words(opts) do
    ignore_empty = Keyword.get(opts, :ignore_empty, false)
    word = Keyword.get(opts, :word)
    file = Keyword.get(opts, :file)
    n = Keyword.get(opts, :n)

    cond do
      word != nil ->
        [word]

      file != nil ->
        read_words_from_file(file, ignore_empty)

      is_integer(n) and n > 0 ->
        List.duplicate("", n)

      true ->
        read_words_from_stdin(ignore_empty)
    end
  end

  defp read_words_from_file(path, ignore_empty) do
    case File.read(path) do
      {:ok, content} ->
        words =
          content
          |> String.split("\n")
          |> Enum.map(&String.trim/1)

        if ignore_empty do
          Enum.reject(words, &(&1 == ""))
        else
          words
        end

      {:error, _reason} ->
        []
    end
  end

  defp read_words_from_stdin(ignore_empty) do
    words =
      IO.stream(:stdio, :line)
      |> Enum.map(&String.trim/1)

    if ignore_empty do
      Enum.reject(words, &(&1 == ""))
    else
      words
    end
  end
end
