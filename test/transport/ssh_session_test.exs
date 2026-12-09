defmodule Drafter.Transport.SSHSessionTest do
  @moduledoc """
  The lifecycle of an ssh session, from the shell `:ssh` runs for a client to its end.

  Covers that a connected session registers a loop and leaves none behind once the
  client disconnects, that the graphics protocol the client answers with reaches the
  session, and that stopping a daemon which has already ended returns `:ok`.
  """

  use ExUnit.Case, async: false

  alias Drafter.TestSupport.{FakeSSHDaemon, FakeSSHTerminal}

  @moduletag :ssh
  @moduletag :tmp_dir

  defmodule Echo do
    @moduledoc false
    use Drafter.App

    def mount(_props), do: %{last: "none"}
    def render(state), do: vertical([label("LAST=#{state.last}")])
    def handle_event({:key, key}, state), do: {:ok, %{state | last: to_string(key)}}
    def handle_event(_event, state), do: {:noreply, state}
  end

  setup %{tmp_dir: tmp_dir} do
    {:ok, daemon} = Drafter.Server.start_ssh(Echo, daemon: FakeSSHDaemon, system_dir: tmp_dir)
    on_exit(fn -> Drafter.Server.stop_ssh(daemon) end)

    {:ok, shell: Keyword.fetch!(FakeSSHDaemon.options(daemon), :shell)}
  end

  defp open(shell) do
    {:ok, terminal} = FakeSSHTerminal.open(shell, "admin")
    assert await_loops(&(&1 > 0)), "the ssh session registered no loop"
    terminal
  end

  defp open_answering(shell, reply) do
    {:ok, terminal} = FakeSSHTerminal.open(shell, "admin")

    assert {:ok, _seen} = collect_until(terminal, FrenchCurve.Capability.probe()),
           "the server never sent the graphics probe"

    FakeSSHTerminal.type(terminal, reply)
    terminal
  end

  defp collect_until(terminal, marker, seen \\ "") do
    receive do
      {FakeSSHTerminal, ^terminal, {:data, data}} ->
        seen = seen <> data

        if String.contains?(seen, marker),
          do: {:ok, seen},
          else: collect_until(terminal, marker, seen)

      {FakeSSHTerminal, ^terminal, :closed} ->
        {:closed, seen}
    after
      5_000 -> {:timeout, seen}
    end
  end

  defp live_loops do
    :drafter_app_registry
    |> :ets.tab2list()
    |> Enum.filter(fn
      {{:loop, _session}, pid} when is_pid(pid) -> Process.alive?(pid)
      _ -> false
    end)
  rescue
    ArgumentError -> []
  end

  defp await_loops(predicate, attempts \\ 60)
  defp await_loops(_predicate, 0), do: false

  defp await_loops(predicate, attempts) do
    if predicate.(length(live_loops())) do
      true
    else
      Process.sleep(50)
      await_loops(predicate, attempts - 1)
    end
  end

  defp loop_protocol(attempts \\ 60)
  defp loop_protocol(0), do: :never_set

  defp loop_protocol(attempts) do
    with [{_key, loop} | _] <- live_loops(),
         {:dictionary, dictionary} <- Process.info(loop, :dictionary),
         {:ok, protocol} <- Keyword.get(dictionary, :drafter_terminal_protocol) do
      protocol
    else
      _ ->
        Process.sleep(50)
        loop_protocol(attempts - 1)
    end
  end

  test "stopping a daemon that has already ended returns :ok", %{tmp_dir: tmp_dir} do
    {:ok, daemon} = Drafter.Server.start_ssh(Echo, daemon: FakeSSHDaemon, system_dir: tmp_dir)
    :ok = Drafter.Server.stop_ssh_listening(daemon)
    :ok = FakeSSHDaemon.finish(daemon)

    assert :ok == Drafter.Server.stop_ssh(daemon)
  end

  test "a client disconnecting leaves no loop behind", %{shell: shell} do
    terminal = open(shell)

    :ok = FakeSSHTerminal.close(terminal)

    assert await_loops(&(&1 == 0)),
           "a closed ssh session left #{length(live_loops())} loop(s) registered"
  end

  test "a client answering the graphics probe is taken at its word", %{shell: shell} do
    open_answering(shell, "\eP>|kitty(0.32.2)\e\\\e[?62;22c")

    assert loop_protocol() == :kitty
  end

  test "a client with no graphics is recorded as having none", %{shell: shell} do
    open_answering(shell, "\e[?62;22c")

    assert loop_protocol() == nil
  end
end
