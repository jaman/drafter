defmodule Drafter.Widget.Trait.MigrationTest do
  use ExUnit.Case, async: true

  alias Drafter.Widget.Button

  describe "Button trait migration" do
    test "keyboard enter still triggers click" do
      state = Button.mount(%{text: "Test", on_click: fn -> {:app_callback, :clicked, nil} end})
      {:ok, new_state, _actions} = Button.handle_event({:key, :enter}, state)
      assert new_state.active == true
    end
  end
end
