defmodule Mangle.Instructions.CommentTest do
  use ExUnit.Case
  use PropCheck

  alias Mangle.VM.State
  alias Mangle.Instructions.Comment
  import Mangle.ProgHelper

  describe "Test the comment instruction" do
    test ~s|first comment| do
      state = Comment.execute(State.from_word(""), [s_value("CVC")])
      assert "CVC" == state.comment
    end

    test ~s|accumultate multiple comments| do
      state =
        State.from_word("")
        |> Comment.execute([s_value("CVC")])
        |> Comment.execute([s_value("VC")])

      assert "CVC\nVC" == state.comment
    end
  end
end
