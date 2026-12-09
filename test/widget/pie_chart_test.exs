defmodule Drafter.Widget.PieChartTest do
  use ExUnit.Case

  alias Drafter.Widget.PieChart

  setup :setup_session_pdict

  defdelegate setup_session_pdict(ctx), to: Drafter.Test.SessionSetup

  describe "render/2" do
    test "renders with empty data" do
      state = PieChart.mount(%{data: []})
      rect = %{width: 20, height: 5}
      strips = PieChart.render(state, rect)
      assert length(strips) == 5
    end
  end
end
