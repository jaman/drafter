defmodule Drafter.Widget.Trait.WidgetMacroTest do
  use ExUnit.Case, async: true

  defmodule TraitWidget do
    use Drafter.Widget, traits: [:focusable]

    defstruct [:label, :focused]

    def mount(props) do
      %__MODULE__{label: Map.get(props, :label, ""), focused: false}
    end

    def render(_state, _rect), do: []
  end

  describe "trait-based focus handling" do
    test "handles focus event" do
      state = TraitWidget.mount(%{label: "test"})
      {:ok, new_state} = TraitWidget.handle_event({:focus}, state)
      assert new_state.focused == true
    end
  end
end
