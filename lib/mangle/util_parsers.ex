defmodule Mangle.UtilParsers do
  import Ergo.Terminals
  import Ergo.Combinators

  def comma, do: char(?,)
  def open_bracket, do: char(?[)
  def close_bracket, do: char(?])

  def iws() do
    ignore(many(hws(), min: 1))
  end

  def iows() do
    ignore(many(hws()))
  end

  def hws() do
    char([?\s, ?\t])
  end

  def newline do
    choice([
      literal("\r\n"),
      char(?\n),
      char(?\r)
    ])
  end
end
