defmodule Drafter.Widget.ButtonTest do
  use ExUnit.Case

  alias Drafter.Widget.Button

  setup :setup_session_pdict

  defdelegate setup_session_pdict(ctx), to: Drafter.Test.SessionSetup

  describe "handle_mouse_up/3" do
    test "does not activate when disabled" do
      state = Button.mount(%{text: "Test", disabled: true})
      assert {:ok, new_state} = Button.handle_mouse_up(0, 0, state)
      assert new_state.active == false
    end
  end

  describe "handle_key/2" do
    test "activates button on space key" do
      state = Button.mount(%{text: "Test"})
      assert {:ok, new_state, _actions} = Button.handle_key(:" ", state)
      assert new_state.active == true
    end
  end
end
