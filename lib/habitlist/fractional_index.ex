defmodule Habitlist.FractionalIndex do
  @moduledoc """
  Fractional indexing for CRDT-compatible ordering.

  Generates lexicographically-ordered position strings that can be inserted
  between any two existing positions without reindexing. Uses lowercase ASCII
  letters (a-z) as the alphabet.

  The algorithm:
  - For first item (both nil): returns "n" (middle of alphabet)
  - For append (after only): adds a character after the midpoint of the last char
  - For prepend (before only): adds a character before the midpoint of the first char
  - For insert between: finds lexicographic midpoint, extending string if needed
  """

  @first_position "n"
  @alphabet_start ?a
  @alphabet_end ?z
  @alphabet_mid ?n

  @typedoc "A position string or nil"
  @type position :: String.t() | nil

  @doc """
  Calculates a position string between `before` and `after_`.

  ## Examples

      iex> Habitlist.FractionalIndex.midpoint(nil, nil)
      "n"

      iex> result = Habitlist.FractionalIndex.midpoint(nil, "n")
      iex> result < "n"
      true

      iex> result = Habitlist.FractionalIndex.midpoint("n", nil)
      iex> result > "n"
      true

      iex> result = Habitlist.FractionalIndex.midpoint("a", "z")
      iex> result > "a" and result < "z"
      true
  """
  @spec midpoint(position(), position()) :: String.t()
  def midpoint(before, after_)

  # Treat empty strings as nil
  def midpoint("", after_), do: midpoint(nil, after_)
  def midpoint(before, ""), do: midpoint(before, nil)

  # First item ever
  def midpoint(nil, nil), do: @first_position

  # Prepend: generate position before `after_`
  def midpoint(nil, after_) when is_binary(after_) do
    prepend(after_)
  end

  # Append: generate position after `before`
  def midpoint(before, nil) when is_binary(before) do
    append(before)
  end

  # Insert between two positions
  def midpoint(before, after_) when is_binary(before) and is_binary(after_) do
    between(before, after_)
  end

  # --- Private helpers ---

  @spec prepend(String.t()) :: String.t()
  defp prepend(after_) do
    prepend(after_, 0, "")
  end

  @spec prepend(String.t(), non_neg_integer(), String.t()) :: String.t()
  defp prepend(after_, index, prefix) do
    char = char_at(after_, index)

    cond do
      # Past end of string - use midpoint of remaining alphabet space
      is_nil(char) ->
        prefix <> <<@alphabet_mid::utf8>>

      # Room before this character
      char > @alphabet_start ->
        mid = div(@alphabet_start + char, 2)
        prefix <> <<mid::utf8>>

      # This char is 'a', carry it forward and recurse deeper
      true ->
        prepend(after_, index + 1, prefix <> "a")
    end
  end

  @spec append(String.t()) :: String.t()
  defp append(before) do
    last_char = String.last(before) |> char_to_int()

    if last_char < @alphabet_end do
      # Room to append - use midpoint between last char and 'z'
      mid_char = div(last_char + @alphabet_end + 1, 2)
      String.slice(before, 0..-2//1) <> <<mid_char::utf8>>
    else
      # Last char is 'z', need to extend
      before <> <<@alphabet_mid::utf8>>
    end
  end

  @spec between(String.t(), String.t()) :: String.t()
  defp between(before, after_) do
    between(before, after_, 0, "")
  end

  @spec between(String.t(), String.t(), non_neg_integer(), String.t()) :: String.t()
  defp between(before, after_, index, prefix) do
    before_char = char_at(before, index) || @alphabet_start
    after_char = char_at(after_, index) || @alphabet_end + 1

    if after_char - before_char > 1 do
      # Room between these chars
      mid_char = div(before_char + after_char, 2)
      prefix <> <<mid_char::utf8>>
    else
      # No room, need to go deeper
      new_prefix = prefix <> <<before_char::utf8>>
      between(before, after_, index + 1, new_prefix)
    end
  end

  @spec char_at(String.t(), non_neg_integer()) :: non_neg_integer() | nil
  defp char_at(str, index) do
    case String.at(str, index) do
      nil -> nil
      char -> char_to_int(char)
    end
  end

  @spec char_to_int(String.t()) :: non_neg_integer()
  defp char_to_int(<<c::utf8>>), do: c
end
