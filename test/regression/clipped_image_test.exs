defmodule Drafter.Regression.ClippedImageTest do
  use ExUnit.Case, async: false

  alias Drafter.WidgetStripCache

  setup do
    WidgetStripCache.create()
    :ok
  end

  test "a widget with nothing on screen is marked invisible" do
    WidgetStripCache.mark_visible(:w, false)

    refute WidgetStripCache.visible?(:w)
    assert WidgetStripCache.visible_rect(:w) == nil
  end
end
