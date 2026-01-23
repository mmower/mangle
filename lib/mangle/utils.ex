defmodule Mangle.Utils do
  defmodule Case do
    def lowercase(char) when is_integer(char) do
      :string.lowercase([char]) |> hd()
    end

    def lowercase({c1, c2}) do
      {lowercase(c1), lowercase(c2)}
    end

    def lowercase({c1, c2, c3}) do
      {lowercase(c1), lowercase(c2), lowercase(c3)}
    end
  end

  defmodule Rotate do
    @doc """
    Rotates a list n positions left or right.

    ## Examples

        iex> ListRotate.rotate([1, 2, 3, 4, 5], 2, :left)
        [3, 4, 5, 1, 2]

        iex> ListRotate.rotate([1, 2, 3, 4, 5], 2, :right)
        [4, 5, 1, 2, 3]
    """
    def rotate_list(list, n, direction \\ :left)

    def rotate_list([], _n, _direction), do: []
    def rotate_list(list, 0, _direction), do: list

    def rotate_list(list, n, :left) do
      len = length(list)
      n = rem(n, len)
      {left, right} = Enum.split(list, n)
      right ++ left
    end

    def rotate_list(list, n, :right) do
      len = length(list)
      n = rem(n, len)
      {left, right} = Enum.split(list, len - n)
      right ++ left
    end
  end
end
