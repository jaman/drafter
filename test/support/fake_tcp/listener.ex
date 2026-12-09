defmodule Drafter.TestSupport.FakeTCP.Listener do
  @moduledoc """
  A `Drafter.TestSupport.FakeTCP` listening socket. It registers under its port,
  queues connections until they are accepted, and closes when its controlling process
  exits.
  """

  use GenServer

  alias Drafter.TestSupport.FakeTCP.Endpoint

  @doc """
  Listen on `port` in `registry` for `owner`. Accepted sockets start in active mode
  when `active` is `true`.
  """
  @spec start(atom(), pid(), :inet.port_number(), boolean()) ::
          {:ok, pid()} | {:error, :eaddrinuse}
  def start(registry, owner, port, active),
    do: GenServer.start(__MODULE__, {registry, owner, port, active})

  @doc "Wait for a connection; the caller controls the socket returned."
  @spec accept(pid()) :: {:ok, pid()} | {:error, :closed}
  def accept(listener) do
    GenServer.call(listener, {:accept, self()}, :infinity)
  catch
    :exit, _closed -> {:error, :closed}
  end

  @doc "Connect `client` to `listener`; `client` controls the socket returned."
  @spec connect(pid(), pid(), boolean()) :: {:ok, pid()} | {:error, :econnrefused}
  def connect(listener, client, active) do
    GenServer.call(listener, {:connect, client, active})
  catch
    :exit, _closed -> {:error, :econnrefused}
  end

  @impl true
  def init({registry, owner, port, active}) do
    case Registry.register(registry, port, nil) do
      {:ok, _registered} ->
        {:ok,
         %{
           monitor: Process.monitor(owner),
           active: active,
           pending: :queue.new(),
           acceptors: :queue.new()
         }}

      {:error, {:already_registered, _listener}} ->
        {:stop, :eaddrinuse}
    end
  end

  @impl true
  def handle_call({:accept, acceptor}, from, state) do
    case :queue.out(state.pending) do
      {{:value, socket}, pending} ->
        :ok = Endpoint.controlling_process(socket, acceptor)
        {:reply, {:ok, socket}, %{state | pending: pending}}

      {:empty, _pending} ->
        {:noreply, %{state | acceptors: :queue.in({from, acceptor}, state.acceptors)}}
    end
  end

  def handle_call({:connect, client, active}, _from, state) do
    {:ok, client_end} = Endpoint.start(client, active)
    {:ok, server_end} = Endpoint.start(self(), state.active)
    :ok = Endpoint.pair(client_end, server_end)
    {:reply, {:ok, client_end}, hand_over(server_end, state)}
  end

  def handle_call(:close, _from, state), do: {:stop, :normal, :ok, state}

  @impl true
  def handle_info({:DOWN, monitor, :process, _owner, _reason}, %{monitor: monitor} = state),
    do: {:stop, :normal, state}

  def handle_info(_message, state), do: {:noreply, state}

  @impl true
  def terminate(_reason, state) do
    state.acceptors
    |> :queue.to_list()
    |> Enum.each(fn {from, _acceptor} -> GenServer.reply(from, {:error, :closed}) end)
  end

  defp hand_over(socket, state) do
    case :queue.out(state.acceptors) do
      {{:value, {from, acceptor}}, acceptors} ->
        :ok = Endpoint.controlling_process(socket, acceptor)
        GenServer.reply(from, {:ok, socket})
        %{state | acceptors: acceptors}

      {:empty, _acceptors} ->
        %{state | pending: :queue.in(socket, state.pending)}
    end
  end
end
