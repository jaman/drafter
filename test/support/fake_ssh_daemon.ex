defmodule Drafter.TestSupport.FakeSSHDaemon do
  @moduledoc """
  A `Drafter.Transport.SSH.Daemon` that listens on nothing. It keeps the options
  `Drafter.Server.start_ssh/2` gave it, so a test can run a session with their
  `:shell` function under `Drafter.TestSupport.FakeSSHTerminal` and call their
  `:pwdfun` as `:ssh` would.

      {:ok, daemon} = Drafter.Server.start_ssh(MyApp, daemon: FakeSSHDaemon, system_dir: dir)
      shell = Keyword.fetch!(FakeSSHDaemon.options(daemon), :shell)
      {:ok, terminal} = FakeSSHTerminal.open(shell, "admin")

  `daemon_info/2` reports the port until `stop_listener/1`, and `[]` after it or once
  the daemon has ended. `stop_daemon/1` exits with `:noproc` for a daemon that has
  ended, as `:ssh.stop_daemon/1` does.
  """

  use GenServer

  @behaviour Drafter.Transport.SSH.Daemon

  @impl Drafter.Transport.SSH.Daemon
  def daemon(port, options), do: GenServer.start(__MODULE__, {port, options})

  @impl Drafter.Transport.SSH.Daemon
  def daemon_info(daemon, keys) do
    info = GenServer.call(daemon, :info)
    for key <- keys, Keyword.has_key?(info, key), do: {key, Keyword.fetch!(info, key)}
  catch
    :exit, _ended -> []
  end

  @impl Drafter.Transport.SSH.Daemon
  def stop_listener(daemon), do: GenServer.call(daemon, :stop_listener)

  @impl Drafter.Transport.SSH.Daemon
  def stop_daemon(daemon), do: :gen.stop(daemon)

  @doc "The `:ssh.daemon/2` options `daemon` was started with."
  @spec options(pid()) :: keyword()
  def options(daemon), do: GenServer.call(daemon, :options)

  @doc """
  End `daemon`, as `:ssh` ends a daemon by itself once its listener has stopped and
  its last connection has ended.
  """
  @spec finish(pid()) :: :ok
  def finish(daemon), do: :gen.stop(daemon)

  @impl GenServer
  def init({port, options}), do: {:ok, %{port: port, options: options, listening: true}}

  @impl GenServer
  def handle_call(:info, _from, %{listening: true} = state),
    do: {:reply, [port: state.port], state}

  def handle_call(:info, _from, state), do: {:reply, [], state}

  def handle_call(:stop_listener, _from, state),
    do: {:reply, :ok, %{state | listening: false}}

  def handle_call(:options, _from, state), do: {:reply, state.options, state}
end
