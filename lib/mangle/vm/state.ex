defmodule Mangle.VM.State do
  @moduledoc """
  The VM state (essentially the registers now that VMContext is a thing) for the
  Mangle string transformation machine.

  ## Fields
  - `input_word` - a readonly binary containing the original input word (register in)
  - `chars` - list of lowercase characters (register w)
  - `vm_flag` - true|false (set by match operations)
  - `pc` - program counter
  - `error` - nil or error message string (halts execution when set)
  - `cursor` - an index register valid from 0..(w.len)
  - `index_registers` - a tuple of 10 numbers (i0-i9)
  - `flag_registers` - a tuple of 10 booleans (f0-f9)
  - `string_registers` - a tuple of 10 char lists (s0-s9)
  - `match_registers` - a tuple of 10 FSM matchers (m0-m9)
  - `char_tables` - map of character table names (:ta through :tz) to CharTable structs
  - `rand_state` - internal state for the random number generator
  - `max_stack_depth` - if recursion hits this level an error occurs
  - `call_stack` - stack containing return addresses from `call` instructions
  - `comment` - current value of any comment
  - `error` - nil or a string containing an error message
  - `halted` - whether a halt instruction has been processed or not, terminating the VM
  - `exit_code` - 0 or a value passed to the halt instruction

  Registers are identified by a key-tuple
  {:register, <type>, <index>}

  Examples:
  - `i0` is `{:register, :index, 0}`
  - `cursor` is `{:register, :index, :cursor}`
  - `rand` is `{:register, :index, :rand}`
  - `w` is `{:register, :index, :word}`
  - `s2` is {:register, :string, 2}`
  - `f7` is {:register, :flag, 7}`
  - `m0` is {:register, :match, 0}`
  - `ta` is {:register, :table, :a}`

  ## Special Registers

  - `c` - cursor register, acts as an index register but clamped to [0, w.len]
  - `r` - random register, reading returns a random value and advances internal state,
           writing sets the seed for reproducible sequences
  - `in` - input word register (read-only), the original word passed to from_word

  ## Property Access

  Properties can be accessed on word buffer and string registers:
  - `{:prop, register, :len}` - length of word buffer
  - `{:prop, register, :li}` - last index of word buffer (max(0, len-1))
  - `{:prop, register, :len}` - length of string register s0
  - `{:prop, register, :li}` - last index of string register s0
  """

  alias __MODULE__
  alias Mangle.CharTable
  alias Mangle.FSMMatcher.FSM

  import Mangle.Guards

  defstruct input_word: "",
            chars: [],
            vm_flag: false,
            pc: 0,
            index_registers: {0, 0, 0, 0, 0, 0, 0, 0, 0, 0},
            cursor: 0,
            flag_registers:
              {false, false, false, false, false, false, false, false, false, false},
            string_registers: {[], [], [], [], [], [], [], [], [], []},
            match_registers:
              {%FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}},
            rand_state: nil,
            char_tables: %{},
            call_stack: [],
            max_stack_depth: 256,
            comment: "",
            error: nil,
            exit_code: 0,
            halted: false

  @type t :: %__MODULE__{
          input_word: String.t(),
          chars: [integer()],
          vm_flag: boolean(),
          pc: integer(),
          index_registers:
            {integer(), integer(), integer(), integer(), integer(), integer(), integer(),
             integer(), integer(), integer()},
          cursor: integer(),
          flag_registers:
            {boolean(), boolean(), boolean(), boolean(), boolean(), boolean(), boolean(),
             boolean(), boolean(), boolean()},
          string_registers:
            {list(any()), list(any()), list(any()), list(any()), list(any()), list(any()),
             list(any()), list(any()), list(any()), list(any())},
          match_registers:
            {%FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}, %FSM{}},
          rand_state: any(),
          char_tables: %{optional(atom()) => [integer()]},
          call_stack: [any()],
          comment: String.t(),
          error: nil | binary(),
          exit_code: integer(),
          halted: boolean()
        }

  @doc """
  Creates a new State from a word string.

  The word is stored in the `input_word` field, accessible via the `in` register.
  The word buffer (`chars`) starts empty. Use `load w, in` to populate
  the word buffer from the input.

  ## Examples

      iex> state = Mangle.VM.State.from_word("Hello")
      iex> state.input_word
      "Hello"
      iex> state.chars
      []
  """
  def from_word(word) when is_binary(word) do
    %State{
      vm_flag: false,
      rand_state: :rand.seed_s(:exsss),
      input_word: String.downcase(word)
    }
  end

  @doc """
  Populates the word buffer from `input_word`.

  This is equivalent to executing `load w, in`. Use this in tests or when
  you need to manually populate the word buffer after creating a state.

  ## Examples

      iex> state = Mangle.VM.State.from_word("Hello") |> Mangle.VM.State.load_word_buffer()
      iex> state.chars
      [?h, ?e, ?l, ?l, ?o]
  """
  def load_word_buffer(%State{input_word: input_word} = state) do
    %State{state | chars: String.to_charlist(input_word)}
  end

  @doc """
  Converts the current state back to a word string.

  ## Examples

      iex> state = Mangle.VM.State.from_word("Hello") |> Mangle.VM.State.load_word_buffer()
      iex> Mangle.VM.State.to_word(state)
      "Hello"
  """
  def to_word(%State{chars: chars}) do
    List.to_string(chars)
  end

  def set_vm_flag(%State{} = state, value) when is_boolean(value) do
    %State{state | vm_flag: value}
  end

  def vm_flag(%State{vm_flag: vm_flag}), do: vm_flag

  def set_error(%State{} = state, message) do
    %State{state | vm_flag: false, error: message}
  end

  def set_max_call_stack_depth(%State{} = state, depth) do
    %State{state | max_stack_depth: depth}
  end

  def max_call_stack_depth(%State{max_stack_depth: depth}), do: depth

  @doc """
  Gets the value of a register.

  Always returns `{value, new_state}` tuple. For regular registers (r0-r7, rc),
  the state is unchanged. For the random register (rr), the RNG state advances.

  ## Examples

      iex> state = %Mangle.VM.State{registers: %{r0: 42}}
      iex> {value, _state} = Mangle.VM.State.get_register(state, :r0)
      iex> value
      42

      iex> state = %Mangle.VM.State{registers: %{r0: 0}}
      iex> {value, _state} = Mangle.VM.State.get_register(state, :r1)
      iex> value
      0

      iex> state = Mangle.VM.State.from_word("test") |> Mangle.VM.State.put_register(:rr, 12345)
      iex> {value, _new_state} = Mangle.VM.State.get_register(state, :rr)
      iex> is_integer(value) and value >= 0
      true
  """
  def get_register(%State{} = state, {:register, :index, :rand}) do
    State.get_random(state)
  end

  def get_register(%State{cursor: cursor} = state, {:register, :index, :cursor}) do
    {cursor, state}
  end

  def get_register(%State{index_registers: registers} = state, {:register, :index, index})
      when is_integer(index) do
    {elem(registers, index), state}
  end

  def get_register(%State{vm_flag: vm_flag} = state, {:register, :flag, :condition}) do
    {vm_flag, state}
  end

  def get_register(%State{flag_registers: registers} = state, {:register, :flag, index})
      when is_integer(index) do
    {elem(registers, index), state}
  end

  def get_register(%State{input_word: input_word} = state, {:register, :string, :in}) do
    {input_word, state}
  end

  def get_register(%State{chars: chars} = state, {:register, :string, :word}) do
    {chars, state}
  end

  def get_register(%State{string_registers: registers} = state, {:register, :string, index})
      when is_integer(index) do
    {elem(registers, index), state}
  end

  def get_register(%State{match_registers: registers} = state, {:register, :match, index})
      when is_integer(index) do
    {elem(registers, index), state}
  end

  def get_register(
        %State{char_tables: tables, rand_state: rand_state} = state,
        {:register, :table, index}
      )
      when is_atom(index) do
    case Map.fetch(tables, index) do
      {:ok, table} ->
        {char, new_rand_state} = CharTable.select_random(table, rand_state)
        {char, %State{state | rand_state: new_rand_state}}

      :error ->
        {0, %State{state | error: "attempt to access uninitialized table register '#{index}'"}}
    end
  end

  def get_char_table(%State{char_tables: tables}, index) when is_atom(index) do
    Map.fetch(tables, index)
  end

  def get_random(%State{rand_state: rand_state} = state) do
    {value, new_rand_state} = :rand.uniform_s(1_000_000_000, rand_state)
    {value - 1, %State{state | rand_state: new_rand_state}}
  end

  def get_property(
        %State{input_word: input_word} = state,
        {:prop, {:register, :string, index}, prop}
      )
      when index == :in and prop == :len do
    {String.length(input_word), state}
  end

  def get_property(
        %State{input_word: input_word} = state,
        {:prop, {:register, :string, index}, prop}
      )
      when index == :in and prop == :li do
    {max(0, String.length(input_word) - 1), state}
  end

  def get_property(state, {:prop, {:register, :string, :word} = register, :len}) do
    {register_length(state, register), state}
  end

  def get_property(state, {:prop, {:register, :string, :word} = register, :li}) do
    idx = max(0, register_length(state, register) - 1)
    {idx, state}
  end

  def get_property(state, {:prop, {:register, :string, _idx} = register, :len}) do
    {register_length(state, register), state}
  end

  def get_property(state, {:prop, {:register, :string, _idx} = register, :li}) do
    idx = max(0, register_length(state, register) - 1)
    {idx, state}
  end

  def register_length(%State{chars: chars}, {:register, :string, :word}) do
    length(chars)
  end

  def register_length(%State{string_registers: registers}, {:register, :string, idx}) do
    length(elem(registers, idx))
  end

  def resolve_value(%State{} = state, {:integer, value}) do
    {value, state}
  end

  def resolve_value(%State{} = state, {:boolean, value}) do
    {value, state}
  end

  def resolve_value(%State{} = state, {:string, value}) do
    {value, state}
  end

  def resolve_value(%State{} = state, {:char, value}) do
    {value, state}
  end

  def resolve_value(%State{} = state, {:freq_map, freqs}) do
    {freqs, state}
  end

  def resolve_value(%State{} = state, {:string_list, strings}) do
    {strings, state}
  end

  def resolve_value(%State{} = state, register) when is_register(register) do
    State.get_register(state, register)
  end

  def resolve_value(%State{} = state, property) when is_index_prop(property) do
    State.get_property(state, property)
  end

  def put_register(%State{} = state, {:register, :index, :rand}, seed) when is_integer(seed) do
    # Use the seed value to initialize RNG state
    %State{state | rand_state: :rand.seed_s(:exsss, {seed, seed, seed})}
  end

  def put_register(%State{} = state, {:register, :index, :rand}, seed_chars)
      when is_list(seed_chars) do
    # Convert string to deterministic integer seed using phash2
    hash = seed_chars |> List.to_string() |> :erlang.phash2()
    %State{state | rand_state: :rand.seed_s(:exsss, {hash, hash, hash})}
  end

  def put_register(%State{chars: chars} = state, {:register, :index, :cursor}, value)
      when is_integer(value) do
    %State{state | cursor: clamp_cursor(value, length(chars))}
  end

  def put_register(%State{} = state, {:register, :string, :in}, _value) do
    %State{state | error: "cannot write to read-only register in"}
  end

  @doc """
  Set the value of an index register using an integer value
  """
  def put_register(%State{index_registers: registers} = state, {:register, :index, index}, value)
      when is_integer(value) do
    %State{state | index_registers: put_elem(registers, index, value)}
  end

  def put_register(%State{} = state, {:register, :flag, :condition}, value)
      when is_boolean(value) do
    %State{state | vm_flag: value}
  end

  def put_register(%State{} = state, {:register, :flag, :condition}, value)
      when is_integer(value) do
    %State{state | vm_flag: value > 0}
  end

  def put_register(%State{flag_registers: registers} = state, {:register, :flag, index}, value)
      when is_integer(value) do
    %State{state | flag_registers: put_elem(registers, index, value > 0)}
  end

  def put_register(%State{flag_registers: registers} = state, {:register, :flag, index}, value)
      when is_boolean(value) do
    %State{state | flag_registers: put_elem(registers, index, value)}
  end

  def put_register(%State{} = state, {:register, :string, :word}, chars) when is_list(chars) do
    %State{state | chars: chars}
  end

  def put_register(
        %State{string_registers: registers} = state,
        {:register, :string, index},
        chars
      )
      when is_list(chars) do
    %State{state | string_registers: put_elem(registers, index, :string.lowercase(chars))}
  end

  def put_register(%State{} = state, dst_register, src_register)
      when is_string_register(dst_register) and is_string_register(src_register) do
    {value, state} = State.get_register(state, src_register)
    State.put_register(state, dst_register, value)
  end

  def put_register(
        %State{char_tables: char_tables} = state,
        {:register, :table, index},
        %CharTable{} = value
      )
      when is_atom(index) do
    %State{state | char_tables: Map.put(char_tables, index, value)}
  end

  def put_register(
        %State{match_registers: registers} = state,
        {:register, :match, index},
        %FSM{} = matcher
      )
      when is_integer(index) do
    %State{state | match_registers: put_elem(registers, index, matcher)}
  end

  @doc """
  Applies register initializations from CLI options to a state.

  ## Options

  The init list should contain tuples:
  - `{:integer, index, value}` - Set integer register i{index} to value
  - `{:string, index, charlist}` - Set string register s{index} to charlist
  - `{:flag, index, boolean}` - Set flag register f{index} to boolean

  ## Examples

      iex> state = State.from_word("test")
      iex> inits = [{:integer, 0, 42}, {:string, 1, ~c"hello"}]
      iex> state = State.apply_register_inits(state, inits)
      iex> {value, _} = State.get_register(state, {:register, :index, 0})
      iex> value
      42
  """
  def apply_register_inits(%State{} = state, []), do: state

  def apply_register_inits(%State{} = state, [{:integer, index, value} | rest]) do
    state
    |> put_register({:register, :index, index}, value)
    |> apply_register_inits(rest)
  end

  def apply_register_inits(%State{} = state, [{:string, index, charlist} | rest]) do
    state
    |> put_register({:register, :string, index}, charlist)
    |> apply_register_inits(rest)
  end

  def apply_register_inits(%State{} = state, [{:flag, index, value} | rest]) do
    state
    |> put_register({:register, :flag, index}, value)
    |> apply_register_inits(rest)
  end

  # Clamps a cursor value to valid bounds [0, len] (allows appending at end)
  defp clamp_cursor(_value, 0), do: 0
  defp clamp_cursor(value, _len) when value < 0, do: 0
  defp clamp_cursor(value, len) when value > len, do: len
  defp clamp_cursor(value, _len), do: value
end
