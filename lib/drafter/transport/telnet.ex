defmodule Drafter.Transport.Telnet do
  @moduledoc false

  alias Drafter.{Compositor, Event, EventHandler, ScreenManager, Session, ThemeManager}
  alias Drafter.Transport.{GenTCP, TelnetDriver}

  @doc """
  Spawn a linked acceptor process listening for telnet clients.

  Returns `{:ok, pid}` once the acceptor is listening. The listen socket is opened
  inside the spawned process, so a bind failure kills the acceptor, and the caller
  through the link, instead of being reported here.

  ## Options

    * `:port` - TCP port, bound on all interfaces. Default: `2323`.
    * `:mode` - `:isolated` or `:shared`. Default: `:isolated`. `:shared` starts (or
      joins) the app's shared-state server.
    * `:mount_props` - map handed to each session's `mount/1`. Default: `%{}`.
    * `:tcp` - the module implementing `Drafter.Transport.TCP` that listens and
      carries each connection. Default: `Drafter.Transport.GenTCP`.

  Unknown options are carried along and ignored.
  """
  @spec start_link(module(), keyword()) :: {:ok, pid()}
  def start_link(app_module, opts \\ []) do
    port = Keyword.get(opts, :port, 2323)
    tcp = Keyword.get(opts, :tcp, GenTCP)
    acceptor_opts = [app_module: app_module, server_opts: opts]
    listening = {self(), make_ref()}
    pid = spawn_link(fn -> accept_loop(tcp, port, acceptor_opts, listening) end)
    await_listening(pid, listening)
    {:ok, pid}
  end

  defp await_listening(pid, {_caller, ready}) do
    monitor = Process.monitor(pid)

    receive do
      {^ready, :listening} -> Process.demonitor(monitor, [:flush])
      {:DOWN, ^monitor, :process, ^pid, _reason} -> :ok
    end
  end

  defp accept_loop(tcp, port, opts, {caller, ready}) do
    {:ok, listen_socket} =
      tcp.listen(port, [
        :binary,
        {:packet, :raw},
        {:active, false},
        {:reuseaddr, true}
      ])

    send(caller, {ready, :listening})
    do_accept(tcp, listen_socket, opts)
  end

  defp do_accept(tcp, listen_socket, opts) do
    case tcp.accept(listen_socket) do
      {:ok, client_socket} ->
        handler = spawn(fn -> await_socket(tcp, client_socket, opts) end)
        :ok = tcp.controlling_process(client_socket, handler)
        send(handler, :socket_ready)
        do_accept(tcp, listen_socket, opts)

      {:error, :closed} ->
        :ok
    end
  end

  defp await_socket(tcp, socket, opts) do
    receive do
      :socket_ready -> handle_connection(tcp, socket, opts)
    after
      5_000 -> tcp.close(socket)
    end
  end

  defp handle_connection(tcp, socket, opts) do
    app_module = Keyword.fetch!(opts, :app_module)
    server_opts = Keyword.get(opts, :server_opts, [])
    mode = Keyword.get(server_opts, :mode, :isolated)
    mount_props = Keyword.get(server_opts, :mount_props, %{})

    {:ok, driver_pid} = TelnetDriver.start_link(socket: socket, tcp: tcp, session: self())
    :ok = tcp.controlling_process(socket, driver_pid)
    :ok = tcp.setopts(socket, active: true)

    session_ctx = start_session_services(driver_pid)
    Event.Manager.subscribe_to(session_ctx.event_manager, self(), :all)
    TelnetDriver.setup(driver_pid, session_ctx.event_manager, Drafter.terminal_opts(app_module))

    session_ctx =
      session_ctx
      |> Map.put(:terminal_env, TelnetDriver.terminal_env(driver_pid))
      |> put_probed_protocol(TelnetDriver.probe(driver_pid))

    session_opts = build_session_opts(app_module, mode, mount_props)

    try do
      Drafter.run_session(app_module, session_ctx, session_opts)
    after
      TelnetDriver.cleanup(driver_pid)
      stop_session_services(session_ctx)
    end
  end

  defp build_session_opts(app_module, :shared, mount_props) do
    shared_state = Session.SharedState.get_or_start(app_module)
    [mode: :shared, shared_state: shared_state, props: mount_props]
  end

  defp build_session_opts(_app_module, mode, mount_props) do
    [mode: mode, props: mount_props]
  end

  defp put_probed_protocol(session_ctx, {:ok, protocol}),
    do: Map.put(session_ctx, :terminal_protocol, protocol)

  defp put_probed_protocol(session_ctx, :unprobed), do: session_ctx

  defp start_session_services(driver_pid) do
    {:ok, em} = Event.Manager.start_link(name: nil)

    {:ok, comp} =
      Compositor.start_link(
        name: nil,
        terminal_driver: {TelnetDriver, driver_pid},
        event_manager: em
      )

    {:ok, tm} = ThemeManager.start_link(name: nil)
    {:ok, eh} = EventHandler.start_link(name: nil)
    {:ok, sm} = ScreenManager.start_link(name: nil, event_handler: eh)

    %{
      event_manager: em,
      compositor: comp,
      screen_manager: sm,
      theme_manager: tm,
      event_handler: eh
    }
  end

  defp stop_session_services(ctx) do
    for {_, pid} <- ctx, is_pid(pid), Process.alive?(pid) do
      Process.exit(pid, :shutdown)
    end
  end
end
