defmodule Drafter.Widget.TraitTest do
  use ExUnit.Case, async: true

  alias Drafter.Widget.Trait

  describe "resolve_all/2" do
    test "auto-adds dependencies" do
      result = Trait.resolve_all([:selectable], [])

      assert Drafter.Widget.Trait.Focusable in result
      assert Drafter.Widget.Trait.Selectable in result
    end

    test "deduplicates traits" do
      result = Trait.resolve_all([:focusable, :selectable], [])
      focusable_count = Enum.count(result, &(&1 == Drafter.Widget.Trait.Focusable))
      assert focusable_count == 1
    end
  end

  describe "build_bitmap/1" do
    test "builds correct bitmap for multiple traits" do
      bitmap =
        Trait.build_bitmap([Drafter.Widget.Trait.Focusable, Drafter.Widget.Trait.Scrollable])

      assert Trait.handles_event?(bitmap, :focus)
      assert Trait.handles_event?(bitmap, :scroll)
      assert Trait.handles_event?(bitmap, :keyboard)
    end
  end
end
