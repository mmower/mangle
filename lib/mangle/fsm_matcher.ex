defmodule Mangle.FSMMatcher do
  defmodule FSM do
    defstruct transitions: %{}, accept?: false
  end

  def step(%FSM{} = state, char) do
    case state.transitions do
      %{^char => next} -> {:ok, next}
      _ -> :dead
    end
  end

  def accept?(%FSM{accept?: true}), do: true
  def accept?(_), do: false

  def insert(%FSM{} = node, []) do
    %{node | accept?: true}
  end

  def insert(%FSM{transitions: transitions} = node, [char | rest]) do
    next_node = Map.get(transitions, char, %FSM{}) |> insert(rest)
    %{node | transitions: Map.put(transitions, char, next_node)}
  end

  def collect_patterns(%FSM{} = fsm) do
    do_collect(fsm, [], [])
  end

  defp do_collect(%FSM{transitions: transitions, accept?: accept?}, current_path, acc) do
    acc = if accept?, do: [current_path |> Enum.reverse() |> List.to_string() | acc], else: acc

    Enum.reduce(transitions, acc, fn {char, next_fsm}, acc ->
      do_collect(next_fsm, [char | current_path], acc)
    end)
  end
end

defimpl String.Chars, for: Mangle.FSMMatcher.FSM do
  def to_string(fsm) do
    patterns = Mangle.FSMMatcher.collect_patterns(fsm)

    case patterns do
      [] -> "FSM(empty)"
      list -> "FSM(#{Enum.join(Enum.sort(list), ", ")})"
    end
  end
end
