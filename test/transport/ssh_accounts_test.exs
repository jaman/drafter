defmodule Drafter.Transport.SSHAccountsTest do
  @moduledoc """
  Serving an app against a `Drafter.Accounts` store: a stranger connects as the
  registration user, fills in the form, and is playing under the new name before
  the connection ends; the account then works for later logins and nothing else does.
  """

  use ExUnit.Case, async: false

  alias Drafter.Accounts
  alias Drafter.TestSupport.{FakeSSHDaemon, FakeSSHTerminal}

  @moduletag :ssh
  @moduletag :tmp_dir

  defmodule Whoami do
    @moduledoc false
    use Drafter.App

    def mount(props), do: %{props: props}
    def render(state), do: vertical([label("user=#{state.props.username}")])
    def handle_event({:key, :c, [:ctrl]}, _state), do: {:stop, :normal}
    def handle_event(_event, state), do: {:noreply, state}
  end

  setup %{tmp_dir: tmp_dir} do
    {:ok, accounts} =
      Accounts.start_link(path: Path.join(tmp_dir, "accounts.bin"), iterations: 1_000)

    :ok = Accounts.register(accounts, "bob", "bobs password", %{seat: 24})

    {:ok, daemon} =
      Drafter.Server.start_ssh(Whoami,
        daemon: FakeSSHDaemon,
        system_dir: tmp_dir,
        auth: {:accounts, accounts},
        register_as: "new"
      )

    on_exit(fn -> Drafter.Server.stop_ssh(daemon) end)

    {:ok, accounts: accounts, options: FakeSSHDaemon.options(daemon)}
  end

  defp open(options, user) do
    {:ok, terminal} = FakeSSHTerminal.open(Keyword.fetch!(options, :shell), user)
    {:ok, _} = collect_until(terminal, FrenchCurve.Capability.probe())
    FakeSSHTerminal.type(terminal, "\e[?62;22c")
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

  test "a stranger registers on first connection and plays under the new name",
       %{options: options, accounts: accounts} do
    terminal = open(options, "new")

    assert {:ok, _} = collect_until(terminal, "Create an account")

    FakeSSHTerminal.type(terminal, "alice\tcorrect horse\tcorrect horse\r")

    assert {:ok, _} = collect_until(terminal, "user=alice")
    assert {:ok, %{username: "alice"}} = Accounts.authenticate(accounts, "alice", "correct horse")
  end

  test "an account logs in with its props in the mount props", %{options: options} do
    terminal = open(options, "bob")

    assert {:ok, _} = collect_until(terminal, "user=bob")
  end

  test "a wrong password and an unknown user are both refused as a denial, not a server error",
       %{options: options} do
    check_password = Keyword.fetch!(options, :pwdfun)
    peer = {{127, 0, 0, 1}, 50_000}

    assert {false, _failures} = check_password.(~c"bob", ~c"not bobs password", peer, :undefined)
    assert {false, _failures} = check_password.(~c"nobody", ~c"bobs password", peer, :undefined)
    assert check_password.(~c"bob", ~c"bobs password", peer, :undefined) == true
  end

  test "cancelling registration ends the session", %{options: options} do
    terminal = open(options, "new")
    assert {:ok, _} = collect_until(terminal, "Create an account")

    FakeSSHTerminal.type(terminal, "\e")

    assert_receive {FakeSSHTerminal, ^terminal, :closed}, 5_000
  end
end
