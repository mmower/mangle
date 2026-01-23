defmodule Mangle.Instructions.Shuffle do
  @moduledoc """
  Shuffles characters using Fisher-Yates algorithm.

  Operates on the word buffer (w) or string registers (s0-s9).

  ## Examples
      # Shuffle word register explicitly
      shuffle w

      # Shuffle portion of word register
      shuffle w, 2, 3

      # Shuffle string register
      shuffle s0

      # Shuffle portion of string register
      shuffle s0, 0, 3
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  import Mangle.ProgHelper

  @impl true
  def opcode, do: :shuffle

  @impl true
  def execute(%State{} = state, [target]) do
    execute(state, [target, i_value(0), len_prop(target)])
  end

  def execute(%State{} = state, [register, idx_spec, len_spec]) do
    {index, state} = State.resolve_value(state, idx_spec)
    {length, state} = State.resolve_value(state, len_spec)
    {chars, state} = State.get_register(state, register)
    {shuffled, state} = shuffle(state, chars, index, length)
    State.put_register(state, register, shuffled)
  end

  def shuffle(%State{} = state, chars, index, length) do
    available = length(chars) - index
    actual_length = min(length, available)

    {before_section, rest} = Enum.split(chars, index)
    {target_section, after_section} = Enum.split(rest, actual_length)
    {shuffled_section, state} = fisher_yates_shuffle(state, target_section)

    {before_section ++ shuffled_section ++ after_section, state}
  end

  # Fisher-Yates shuffle algorithm
  # Returns {shuffled_list, new_rand_state}
  defp fisher_yates_shuffle(%State{rand_state: rand_state} = state, section)
       when is_list(section) do
    arr = :array.from_list(section)
    n = :array.size(arr)

    {shuffled_arr, final_rand_state} =
      Enum.reduce((n - 1)..1//-1, {arr, rand_state}, fn i, {acc_arr, acc_rand} ->
        # Generate random index j in range [0, i]
        {j, new_rand} = :rand.uniform_s(i + 1, acc_rand)
        # Convert from 1-based to 0-based
        j = j - 1

        # Swap elements at i and j
        val_i = :array.get(i, acc_arr)
        val_j = :array.get(j, acc_arr)
        swapped_arr = :array.set(i, val_j, :array.set(j, val_i, acc_arr))

        {swapped_arr, new_rand}
      end)

    {:array.to_list(shuffled_arr), %State{state | rand_state: final_rand_state}}
  end
end
