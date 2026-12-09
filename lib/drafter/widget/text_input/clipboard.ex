defmodule Drafter.Widget.TextInput.Clipboard do
  @moduledoc false

  alias Drafter.Widget.TextInput.Selection

  @spec copy_selection(map()) :: :ok
  def copy_selection(state) do
    {sel_start, sel_end} = Selection.get_selection_range(state)
    Drafter.Clipboard.copy(String.slice(state.text, sel_start, sel_end - sel_start))
    :ok
  end

  @spec cut_selection(map()) :: map()
  def cut_selection(state) do
    copy_selection(state)
    Selection.delete_selection(state)
  end

  @spec clipboard_text() :: String.t()
  def clipboard_text do
    case Drafter.Clipboard.paste() do
      {:ok, text} -> Drafter.Clipboard.sanitize(text)
      {:error, _reason} -> ""
    end
  end
end
