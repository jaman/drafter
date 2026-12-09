defmodule Drafter.Widget.MeterTest do
  use ExUnit.Case
  alias Drafter.Widget.Meter
  setup :setup_session_pdict

  defdelegate setup_session_pdict(ctx), to: Drafter.Test.SessionSetup

  describe "horizontal render" do
    test "renders two strips with label" do
      state = Meter.mount(%{value: 0.5, label: "Memory"})
      rect = %{width: 30, height: 2}
      strips = Meter.render(state, rect)
      assert length(strips) == 2
    end
  end

  describe "vertical render" do
    test "renders vertical with label and value" do
      state = Meter.mount(%{value: 0.7, orientation: :vertical, label: "Disk"})
      rect = %{width: 10, height: 10}
      strips = Meter.render(state, rect)
      label_row = 1
      value_row = 1
      bar_rows = 10 - label_row - value_row
      assert length(strips) == label_row + bar_rows + value_row
    end
  end
end
