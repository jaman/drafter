defmodule Drafter.Widget.TextInputTest do
  use ExUnit.Case
  alias Drafter.Widget.TextInput

  setup :setup_session_pdict

  defdelegate setup_session_pdict(ctx), to: Drafter.Test.SessionSetup

  describe "named keys while focused" do
    test "a key with no glyph bubbles rather than being swallowed" do
      state = %{TextInput.mount(%{}) | focused: true}
      assert {:bubble, ^state} = TextInput.handle_event({:key, :escape}, state)
      assert {:bubble, ^state} = TextInput.handle_event({:key, :f5}, state)
    end
  end

  describe "handle_event/2 char insertion" do
    test "inserts at correct position mid-text" do
      state = TextInput.mount(%{text: "ac", cursor_position: 1, focused: true})
      assert {:ok, new_state} = TextInput.handle_event({:char, ?b}, state)
      assert new_state.text == "abc"
      assert new_state.cursor_position == 2
    end

    test "does not insert when not focused" do
      state = TextInput.mount(%{focused: false})
      assert {:noreply, _} = TextInput.handle_event({:char, ?a}, state)
    end
  end

  describe "handle_event/2 paste" do
    test "a paste replaces the selected text" do
      state = TextInput.mount(%{text: "hello world", focused: true})
      selected = %{state | selection_start: 0, selection_end: 5, cursor_position: 5}

      assert {:ok, pasted} = TextInput.handle_event({:bracketed_paste, "bye"}, selected)
      assert pasted.text == "bye world"
      assert pasted.cursor_position == 3
    end

    test "a paste holding a character the type refuses is refused whole" do
      state = TextInput.mount(%{text: "12", cursor_position: 2, focused: true, type: :integer})

      assert {:noreply, %{text: "12"}} = TextInput.handle_event({:bracketed_paste, "3a4"}, state)
    end

    test "a paste that would exceed max_length is refused whole" do
      state = TextInput.mount(%{text: "abc", cursor_position: 3, focused: true, max_length: 5})

      assert {:noreply, %{text: "abc"}} = TextInput.handle_event({:bracketed_paste, "def"}, state)
    end

    test "selected text a paste replaces does not count toward max_length" do
      state = TextInput.mount(%{text: "abcde", focused: true, max_length: 5})
      selected = %{state | selection_start: 2, selection_end: 4, cursor_position: 4}

      assert {:ok, %{text: "abxye"}} = TextInput.handle_event({:bracketed_paste, "xy"}, selected)
    end
  end

  describe "handle_event/2 backspace" do
    test "does nothing at position 0" do
      state = TextInput.mount(%{text: "ab", cursor_position: 0, focused: true})
      assert {:noreply, _} = TextInput.handle_event({:key, :backspace}, state)
    end

    test "backspace mid-text removes correct character" do
      state = TextInput.mount(%{text: "abc", cursor_position: 2, focused: true})
      assert {:ok, new_state} = TextInput.handle_event({:key, :backspace}, state)
      assert new_state.text == "ac"
      assert new_state.cursor_position == 1
    end
  end

  describe "scroll_offset regression" do
    test "scroll does not trigger until cursor reaches the content width boundary" do
      state = TextInput.mount(%{focused: true, width: 10})

      state =
        Enum.reduce(1..9, state, fn _, acc ->
          {:ok, next} = TextInput.handle_event({:char, ?x}, acc)
          next
        end)

      assert state.cursor_position == 9
      assert state.scroll_offset == 0
    end

    test "scroll triggers when cursor reaches position equal to width" do
      state = TextInput.mount(%{focused: true, width: 10})

      state =
        Enum.reduce(1..10, state, fn _, acc ->
          {:ok, next} = TextInput.handle_event({:char, ?x}, acc)
          next
        end)

      assert state.cursor_position == 10
      assert state.scroll_offset == 1
    end
  end
end
