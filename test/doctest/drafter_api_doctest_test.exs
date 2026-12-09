defmodule Drafter.ApiDoctestTest do
  use ExUnit.Case, async: true

  doctest Drafter
  doctest Drafter.Clipboard
end
