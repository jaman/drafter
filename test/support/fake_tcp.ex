defmodule Drafter.TestSupport.FakeTCP do
  @moduledoc """
  A `Drafter.Transport.TCP` held in memory. A listener is found by its port in a
  registry instead of being bound by the operating system, and a connection is two
  endpoint processes passing bytes to each other.

  The calls behave as `:gen_tcp`'s do for what the telnet server uses:

    * `listen/2` refuses a port already listened on with `{:error, :eaddrinuse}`.
    * `accept/1` waits for a client's `connect/2`.
    * A socket in active mode sends its controlling process `{:tcp, socket, data}`,
      and `{:tcp_closed, socket}` once the peer closes.
    * `recv/3` reads a passive socket, with length `0` only.
    * A socket closes when its controlling process exits, and calls on a closed
      socket return `{:error, :closed}`.

  Start the registry with `child_spec/1` before listening.

      {:ok, _server} = Drafter.Server.start_telnet(MyApp, port: 2323, tcp: FakeTCP)
      {:ok, socket} = FakeTCP.connect(2323, active: false)
      :ok = FakeTCP.send(socket, "q")
      {:ok, bytes} = FakeTCP.recv(socket, 0, 500)
  """

  @behaviour Drafter.Transport.TCP

  import Kernel, except: [send: 2]

  alias Drafter.TestSupport.FakeTCP.{Endpoint, Listener}

  @doc "The registry of listeners by port, for the test run's supervision tree."
  @spec child_spec(term()) :: Supervisor.child_spec()
  def child_spec(_arg), do: Registry.child_spec(keys: :unique, name: __MODULE__)

  @doc """
  Connect to the listener on `port`, as a client does. The caller controls the socket
  returned. Options: `:active`, default `true`.
  """
  @spec connect(:inet.port_number(), [term()]) :: {:ok, pid()} | {:error, :econnrefused}
  def connect(port, options \\ []) do
    case Registry.lookup(__MODULE__, port) do
      [{listener, _value}] -> Listener.connect(listener, self(), active?(options))
      [] -> {:error, :econnrefused}
    end
  end

  @impl true
  def listen(port, options), do: Listener.start(__MODULE__, self(), port, active?(options))

  @impl true
  def accept(listen_socket), do: Listener.accept(listen_socket)

  @impl true
  def controlling_process(socket, pid), do: Endpoint.controlling_process(socket, pid)

  @impl true
  def send(socket, data), do: Endpoint.write(socket, data)

  @impl true
  def recv(socket, 0, timeout), do: Endpoint.read(socket, timeout)

  @impl true
  def setopts(socket, options), do: Endpoint.setopts(socket, options)

  @impl true
  def close(socket) do
    GenServer.call(socket, :close)
  catch
    :exit, _closed -> :ok
  end

  defp active?(options), do: :proplists.get_value(:active, options, true)
end
