defmodule Drafter.LoggingTest do
  use ExUnit.Case, async: true

  alias Drafter.Logging

  test "no :log option silences the console and writes no file" do
    assert Logging.plan([]) == :silence
  end

  test "log: true plans a file at drafter.log in the cwd" do
    assert {:file, path, :debug} = Logging.plan(log: true)
    assert String.ends_with?(path, "drafter.log")
  end
end
