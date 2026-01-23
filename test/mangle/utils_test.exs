defmodule Mangle.UtilsTest do
  use ExUnit.Case, async: true

  alias Mangle.Utils.Case

  describe "lowercase/1" do
    test "handles single character codepoint" do
      assert Case.lowercase(?A) == ?a
      assert Case.lowercase(?a) == ?a
      assert Case.lowercase(?Z) == ?z
    end

    test "handles digraph tuple" do
      # {?O, ?U} should become {?o, ?u}
      assert Case.lowercase({?O, ?U}) == {?o, ?u}
      assert Case.lowercase({?o, ?u}) == {?o, ?u}
      assert Case.lowercase({?S, ?H}) == {?s, ?h}
    end

    test "handles trigraph tuple" do
      # {?K, ?T, ?H} should become {?k, ?t, ?h}
      assert Case.lowercase({?K, ?T, ?H}) == {?k, ?t, ?h}
      assert Case.lowercase({?k, ?t, ?h}) == {?k, ?t, ?h}
    end
  end
end
