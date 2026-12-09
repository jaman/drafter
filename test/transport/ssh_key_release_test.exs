defmodule Drafter.Transport.SSHKeyReleaseTest do
  @moduledoc """
  An app that asks for key releases sees its ssh clients' confirmation and their
  releases, and has the kitty keyboard protocol turned off again in their terminals
  when the session ends.
  """

  use ExUnit.Case, async: false

  alias Drafter.Terminal.KittyKeyboard
  alias Drafter.TestSupport.{FakeSSHDaemon, FakeSSHTerminal}

  @moduletag :ssh
  @moduletag :tmp_dir

  defmodule Held do
    @moduledoc false
    use Drafter.App, key_release: true

    def mount(props), do: %{props: props, released: nil, supported: false}
    def render(state), do: vertical([label("released=#{inspect(state.released)}")])

    def handle_event({:key_up, key, _mods}, state), do: {:ok, %{state | released: key}}
    def handle_event({:key_release_support, true}, state), do: {:ok, %{state | supported: true}}
    def handle_event(_event, state), do: {:noreply, state}
  end

  setup %{tmp_dir: tmp_dir} do
    {:ok, daemon} =
      Drafter.Server.start_ssh(Held,
        daemon: FakeSSHDaemon,
        system_dir: tmp_dir,
        auth: [{"admin", "admin"}, {"alice", "pw", %{pulse_port: 24_713}}]
      )

    on_exit(fn -> Drafter.Server.stop_ssh(daemon) end)

    {:ok, shell: Keyword.fetch!(FakeSSHDaemon.options(daemon), :shell)}
  end

  defp connect(shell, user) do
    {:ok, terminal} = FakeSSHTerminal.open(shell, user)
    {:ok, _seen} = collect_until(terminal, FrenchCurve.Capability.probe())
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

  defp loop_pid(attempts \\ 60)
  defp loop_pid(0), do: nil

  defp loop_pid(attempts) do
    case live_loops() do
      [{_key, pid} | _] ->
        pid

      [] ->
        Process.sleep(50)
        loop_pid(attempts - 1)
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

  defp loop_state(pid), do: Drafter.Test.get_state(%{app_pid: pid})

  defp await(fun, attempts \\ 40) do
    case fun.() do
      {:ok, value} ->
        value

      _ when attempts > 0 ->
        Process.sleep(50)
        await(fun, attempts - 1)

      other ->
        flunk("gave up waiting: #{inspect(other)}")
    end
  end

  test "a confirming terminal's releases reach the app and the session knows", %{shell: shell} do
    terminal = connect(shell, "admin")
    FakeSSHTerminal.type(terminal, "\e[?27u\e[?62;22c")

    pid = loop_pid()
    assert pid

    FakeSSHTerminal.type(terminal, "\e[97;1:3u")

    assert :ok ==
             await(fn ->
               with {:dictionary, dict} <- Process.info(pid, :dictionary),
                    true <- Keyword.get(dict, :drafter_key_release, false) do
                 {:ok, :ok}
               else
                 _ -> :not_yet
               end
             end)

    state =
      await(fn ->
        case loop_state(pid) do
          %{released: :a} = state -> {:ok, state}
          _ -> :not_yet
        end
      end)

    assert state.supported
  end

  test "the protocol is popped when the session ends", %{shell: shell} do
    terminal = connect(shell, "admin")
    FakeSSHTerminal.type(terminal, "\e[?62;22c")
    pid = loop_pid()

    FakeSSHTerminal.type(terminal, "\x11")

    assert {:ok, _} = collect_until(terminal, KittyKeyboard.pop())
    refute await(fn -> if Process.alive?(pid), do: :alive, else: {:ok, false} end)
  end

  test "a user's own props reach mount", %{shell: shell} do
    terminal = connect(shell, "alice")
    FakeSSHTerminal.type(terminal, "\e[?62;22c")
    pid = loop_pid()

    state = await(fn -> {:ok, loop_state(pid)} end)
    assert state.props.username == "alice"
    assert state.props.pulse_port == 24_713
  end
end
