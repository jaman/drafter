defmodule Drafter.LayoutDockTest do
  use ExUnit.Case, async: true

  alias Drafter.Layout

  defp input(opts), do: {:text_input, opts}

  describe "dock_edge" do
    test "a footer is docked to the bottom without saying so" do
      assert Layout.dock_edge({:footer, []}) == :bottom
    end

    test "a meaningless edge is ignored rather than honored" do
      assert Layout.dock_edge(input(dock: :sideways)) == nil
    end
  end

  describe "partition_docked" do
    test "separates docked components from the flow, keeping order" do
      children = [input(dock: :top), input([]), {:footer, []}, input([])]
      {docked, flowing} = Layout.partition_docked(children)

      assert Enum.map(docked, &elem(&1, 1)) == [:top, :bottom]
      assert length(flowing) == 2
    end

    test "no docked components leaves the flow untouched" do
      children = [input([]), input([])]
      assert {[], ^children} = Layout.partition_docked(children)
    end
  end
end
