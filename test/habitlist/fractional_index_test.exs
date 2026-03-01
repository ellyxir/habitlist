defmodule Habitlist.FractionalIndexTest do
  use ExUnit.Case, async: true

  alias Habitlist.FractionalIndex

  describe "midpoint/2" do
    test "returns 'n' when both args are nil (first item)" do
      assert FractionalIndex.midpoint(nil, nil) == "n"
    end

    test "returns value before 'after' when before is nil (prepend)" do
      # Prepending before "n" should give something < "n"
      result = FractionalIndex.midpoint(nil, "n")
      assert result < "n"
      assert is_binary(result)
    end

    test "returns value after 'before' when after is nil (append)" do
      # Appending after "n" should give something > "n"
      result = FractionalIndex.midpoint("n", nil)
      assert result > "n"
      assert is_binary(result)
    end

    test "returns midpoint between two characters with room" do
      # Between "a" and "z" there's plenty of room
      result = FractionalIndex.midpoint("a", "z")
      assert result > "a"
      assert result < "z"
    end

    test "returns midpoint between two adjacent characters by extending" do
      # Between "a" and "b" there's no single char, so extend
      result = FractionalIndex.midpoint("a", "b")
      assert result > "a"
      assert result < "b"
      # Should be longer than single char since we had to extend
      assert String.length(result) > 1
    end

    test "returns midpoint between multi-char strings" do
      result = FractionalIndex.midpoint("abc", "abd")
      assert result > "abc"
      assert result < "abd"
    end

    test "handles prepending before a multi-char string" do
      result = FractionalIndex.midpoint(nil, "abc")
      assert result < "abc"
    end

    test "handles appending after a multi-char string" do
      result = FractionalIndex.midpoint("xyz", nil)
      assert result > "xyz"
    end

    test "consecutive appends produce increasing positions" do
      pos1 = FractionalIndex.midpoint(nil, nil)
      pos2 = FractionalIndex.midpoint(pos1, nil)
      pos3 = FractionalIndex.midpoint(pos2, nil)

      assert pos1 < pos2
      assert pos2 < pos3
    end

    test "consecutive prepends produce decreasing positions" do
      pos1 = FractionalIndex.midpoint(nil, nil)
      pos2 = FractionalIndex.midpoint(nil, pos1)
      pos3 = FractionalIndex.midpoint(nil, pos2)

      assert pos1 > pos2
      assert pos2 > pos3
    end

    test "multiple insertions between same pair stay ordered" do
      before = "a"
      after_ = "z"

      mid1 = FractionalIndex.midpoint(before, after_)
      mid2 = FractionalIndex.midpoint(before, mid1)
      mid3 = FractionalIndex.midpoint(mid2, mid1)

      assert before < mid2
      assert mid2 < mid3
      assert mid3 < mid1
      assert mid1 < after_
    end

    test "handles empty string as before (treated as nil)" do
      result = FractionalIndex.midpoint("", "n")
      assert result < "n"
    end

    test "handles empty string as after (treated as nil)" do
      result = FractionalIndex.midpoint("n", "")
      assert result > "n"
    end
  end
end
