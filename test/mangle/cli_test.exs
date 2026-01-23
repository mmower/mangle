defmodule Mangle.CLITest do
  use ExUnit.Case, async: true

  alias Mangle.CLI

  import Mangle.ProgHelper

  @fixtures_path Path.join([__DIR__, "..", "fixtures"])

  describe "run/1" do
    test "returns error when no arguments provided" do
      assert {:error, :no_program_file} = CLI.run([])
    end

    test "returns error when program file does not exist" do
      assert {:error, {:file_not_found, "nonexistent.mangle"}} =
               CLI.run(["nonexistent.mangle"])
    end

    test "returns error when program has parse errors" do
      path = Path.join(@fixtures_path, "invalid.mangle")
      assert {:error, {:parse_error, _reason}} = CLI.run([path])
    end
  end

  describe "process_words/2" do
    test "transforms words using the program" do
      # Simple program that loads input and halts (identity)
      program =
        make_program([
          load_ins(w_register(), in_register()),
          halt_ins()
        ])

      assert CLI.process_words(program, ["hello", "world"]) == [
               {:ok, {[], "hello", []}},
               {:ok, {[], "world", []}}
             ]
    end

    test "processes N empty strings for generative mode" do
      program =
        make_program([
          load_ins(w_register(), s_value("foo")),
          halt_ins()
        ])

      assert CLI.process_words(program, ["", "", ""]) == [
               {:ok, {[], "foo", []}},
               {:ok, {[], "foo", []}},
               {:ok, {[], "foo", []}}
             ]
    end
  end

  describe "parse_args/1" do
    test "parses program file without options" do
      assert CLI.parse_args(["test.mangle"]) == {:ok, "test.mangle", []}
    end

    test "parses --trace flag before program file" do
      assert CLI.parse_args(["--trace", "test.mangle"]) == {:ok, "test.mangle", [trace: true]}
    end

    test "parses --trace flag after program file" do
      assert CLI.parse_args(["test.mangle", "--trace"]) == {:ok, "test.mangle", [trace: true]}
    end

    test "returns error when no program file provided" do
      assert CLI.parse_args([]) == {:error, :no_program_file}
    end

    test "returns error when only --trace provided" do
      assert CLI.parse_args(["--trace"]) == {:error, :no_program_file}
    end

    test "parses --ignore-empty flag before program file" do
      assert CLI.parse_args(["--ignore-empty", "test.mangle"]) ==
               {:ok, "test.mangle", [ignore_empty: true]}
    end

    test "parses --ignore-empty flag after program file" do
      assert CLI.parse_args(["test.mangle", "--ignore-empty"]) ==
               {:ok, "test.mangle", [ignore_empty: true]}
    end

    test "parses both --trace and --ignore-empty flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--trace", "--ignore-empty", "test.mangle"])

      assert Keyword.get(opts, :trace) == true
      assert Keyword.get(opts, :ignore_empty) == true
    end

    test "parses --stack-depth with integer value" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--stack-depth", "100", "test.mangle"])

      assert Keyword.get(opts, :stack_depth) == 100
    end

    test "parses --stack-depth after program file" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["test.mangle", "--stack-depth", "50"])

      assert Keyword.get(opts, :stack_depth) == 50
    end

    test "parses --stack-depth with other flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--trace", "--stack-depth", "200", "test.mangle"])

      assert Keyword.get(opts, :trace) == true
      assert Keyword.get(opts, :stack_depth) == 200
    end

    test "parses --explain flag before program file" do
      assert CLI.parse_args(["--explain", "test.mangle"]) == {:ok, "test.mangle", [explain: true]}
    end

    test "parses --explain flag after program file" do
      assert CLI.parse_args(["test.mangle", "--explain"]) == {:ok, "test.mangle", [explain: true]}
    end

    test "parses --explain with other flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--explain", "--ignore-empty", "test.mangle"])

      assert Keyword.get(opts, :explain) == true
      assert Keyword.get(opts, :ignore_empty) == true
    end

    test "parses --n flag with integer value" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["--n", "5", "test.mangle"])
      assert Keyword.get(opts, :n) == 5
    end

    test "parses --n flag after program file" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["test.mangle", "--n", "10"])
      assert Keyword.get(opts, :n) == 10
    end

    test "parses --n with other flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--trace", "--n", "3", "test.mangle"])

      assert Keyword.get(opts, :trace) == true
      assert Keyword.get(opts, :n) == 3
    end
  end

  describe "parse_args/1 --quiet flag" do
    test "parses --quiet flag before program file" do
      assert CLI.parse_args(["--quiet", "test.mangle"]) == {:ok, "test.mangle", [quiet: true]}
    end

    test "parses --quiet flag after program file" do
      assert CLI.parse_args(["test.mangle", "--quiet"]) == {:ok, "test.mangle", [quiet: true]}
    end

    test "parses --quiet with other flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--quiet", "--ignore-empty", "test.mangle"])

      assert Keyword.get(opts, :quiet) == true
      assert Keyword.get(opts, :ignore_empty) == true
    end
  end

  describe "parse_args/1 --compare flag" do
    test "parses --compare flag before program file" do
      assert CLI.parse_args(["--compare", "test.mangle"]) ==
               {:ok, "test.mangle", [compare: true]}
    end

    test "parses --compare flag after program file" do
      assert CLI.parse_args(["test.mangle", "--compare"]) ==
               {:ok, "test.mangle", [compare: true]}
    end

    test "parses --compare with other flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--compare", "--quiet", "test.mangle"])

      assert Keyword.get(opts, :compare) == true
      assert Keyword.get(opts, :quiet) == true
    end
  end

  describe "format_error/1" do
    test "formats no_program_file error" do
      error_msg = CLI.format_error(:no_program_file)
      assert error_msg =~ "Usage: mangle"
      assert error_msg =~ "--word WORD"
      assert error_msg =~ "--file PATH"
    end

    test "formats file_not_found error" do
      assert CLI.format_error({:file_not_found, "test.mangle"}) ==
               "Error: File not found: test.mangle"
    end

    test "formats parse_error" do
      assert CLI.format_error({:parse_error, "missing start block"}) ==
               "Parse error: missing start block"
    end
  end

  describe "parse_args/1 --word flag" do
    test "parses --word with a single word" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["--word", "hello", "test.mangle"])
      assert Keyword.get(opts, :word) == "hello"
    end

    test "parses --word after program file" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["test.mangle", "--word", "world"])
      assert Keyword.get(opts, :word) == "world"
    end

    test "parses --word with other flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--trace", "--word", "test", "test.mangle"])

      assert Keyword.get(opts, :trace) == true
      assert Keyword.get(opts, :word) == "test"
    end
  end

  describe "parse_args/1 --file flag" do
    test "parses --file with a file path" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["--file", "words.txt", "test.mangle"])
      assert Keyword.get(opts, :file) == "words.txt"
    end

    test "parses --file after program file" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["test.mangle", "--file", "input.txt"])
      assert Keyword.get(opts, :file) == "input.txt"
    end

    test "parses --file with other flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--trace", "--file", "data.txt", "test.mangle"])

      assert Keyword.get(opts, :trace) == true
      assert Keyword.get(opts, :file) == "data.txt"
    end
  end

  describe "parse_args/1 register initialization" do
    test "parses -i0 with integer value" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-i0", "42", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:integer, 0, 42}]
    end

    test "parses -i9 with integer value" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-i9", "100", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:integer, 9, 100}]
    end

    test "parses negative integer value" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-i0", "-5", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:integer, 0, -5}]
    end

    test "parses -s0 with string value" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-s0", "hello", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:string, 0, ~c"hello"}]
    end

    test "parses -s2 with string value" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-s2", "frob", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:string, 2, ~c"frob"}]
    end

    test "parses -f0 true" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-f0", "true", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:flag, 0, true}]
    end

    test "parses -f3 false" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-f3", "false", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:flag, 3, false}]
    end

    test "parses -f1 t as true" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-f1", "t", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:flag, 1, true}]
    end

    test "parses -f2 f as false" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-f2", "f", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:flag, 2, false}]
    end

    test "parses multiple register args" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["-i0", "1", "-s2", "test", "-i5", "99", "-f0", "t", "test.mangle"])

      inits = Keyword.get(opts, :init_registers)
      assert {:integer, 0, 1} in inits
      assert {:string, 2, ~c"test"} in inits
      assert {:integer, 5, 99} in inits
      assert {:flag, 0, true} in inits
    end

    test "register args can appear before program file" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["-i0", "42", "test.mangle"])
      assert Keyword.get(opts, :init_registers) == [{:integer, 0, 42}]
    end

    test "register args can appear after program file" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["test.mangle", "-i0", "42"])
      assert Keyword.get(opts, :init_registers) == [{:integer, 0, 42}]
    end

    test "register args work with other flags" do
      assert {:ok, "test.mangle", opts} =
               CLI.parse_args(["--trace", "-i0", "5", "--stack-depth", "100", "test.mangle"])

      assert Keyword.get(opts, :trace) == true
      assert Keyword.get(opts, :stack_depth) == 100
      assert Keyword.get(opts, :init_registers) == [{:integer, 0, 5}]
    end

    test "no init_registers key when no register args provided" do
      assert {:ok, "test.mangle", opts} = CLI.parse_args(["test.mangle"])
      assert Keyword.get(opts, :init_registers) == nil
    end
  end
end
