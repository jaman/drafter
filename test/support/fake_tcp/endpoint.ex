defmodule Drafter.TestSupport.FakeTCP.Endpoint do
  @moduledoc """
  One end of a `Drafter.TestSupport.FakeTCP` connection. It holds what its peer sent
  until its controlling process reads it, or in active mode sends it on as `{:tcp,
  socket, data}`. It closes, telling its peer, when its controlling process exits.
  """

  use GenServer

  @doc "Start an endpoint controlled by `owner`, in active mode when `active` is `true`."
  @spec start(pid(), boolean()) :: {:ok, pid()}
  def start(owner, active), do: GenServer.start(__MODULE__, {owner, active})

  @doc "Connect two endpoints to each other."
  @spec pair(pid(), pid()) :: :ok
  def pair(one, other) do
    :ok = GenServer.call(one, {:peer, other})
    :ok = GenServer.call(other, {:peer, one})
  end

  @doc "Send `data` to the peer."
  @spec write(pid(), iodata()) :: :ok | {:error, :closed}
  def write(socket, data), do: call(socket, {:write, IO.iodata_to_binary(data)}, 5_000)

  @doc "Read what a passive endpoint holds, waiting up to `timeout` for something to arrive."
  @spec read(pid(), timeout()) :: {:ok, binary()} | {:error, :closed | :timeout | :einval}
  def read(socket, timeout), do: call(socket, {:read, timeout}, read_deadline(timeout))

  @doc "Set `:active`; other options are accepted and have no effect."
  @spec setopts(pid(), [term()]) :: :ok | {:error, :closed}
  def setopts(socket, options), do: call(socket, {:setopts, options}, 5_000)

  @doc "Give the endpoint to `pid`. Only its current controlling process may."
  @spec controlling_process(pid(), pid()) :: :ok | {:error, :closed | :not_owner}
  def controlling_process(socket, pid),
    do: call(socket, {:controlling_process, pid}, 5_000)

  @impl true
  def init({owner, active}) do
    {:ok,
     %{
       owner: owner,
       monitor: Process.monitor(owner),
       peer: nil,
       active: active,
       buffer: "",
       peer_closed: false,
       reader: nil
     }}
  end

  @impl true
  def handle_call({:peer, peer}, _from, state), do: {:reply, :ok, %{state | peer: peer}}

  def handle_call({:write, _data}, _from, %{peer_closed: true} = state),
    do: {:reply, {:error, :closed}, state}

  def handle_call({:write, data}, _from, state) do
    send(state.peer, {:deliver, data})
    {:reply, :ok, state}
  end

  def handle_call({:read, _timeout}, _from, %{active: true} = state),
    do: {:reply, {:error, :einval}, state}

  def handle_call({:read, _timeout}, _from, %{buffer: buffer} = state) when buffer != "",
    do: {:reply, {:ok, buffer}, %{state | buffer: ""}}

  def handle_call({:read, _timeout}, _from, %{peer_closed: true} = state),
    do: {:reply, {:error, :closed}, state}

  def handle_call({:read, timeout}, from, state) do
    reference = make_ref()
    schedule_read_timeout(reference, timeout)
    {:noreply, %{state | reader: {from, reference}}}
  end

  def handle_call({:setopts, options}, _from, state) do
    {:reply, :ok, set_active(:proplists.get_value(:active, options, state.active), state)}
  end

  def handle_call({:controlling_process, pid}, {caller, _tag}, %{owner: caller} = state) do
    Process.demonitor(state.monitor, [:flush])
    {:reply, :ok, %{state | owner: pid, monitor: Process.monitor(pid)}}
  end

  def handle_call({:controlling_process, _pid}, _from, state),
    do: {:reply, {:error, :not_owner}, state}

  def handle_call(:close, _from, state), do: {:stop, :normal, :ok, hang_up(state)}

  @impl true
  def handle_info({:deliver, data}, %{active: true} = state) do
    send(state.owner, {:tcp, self(), data})
    {:noreply, state}
  end

  def handle_info({:deliver, data}, %{reader: {from, _reference}} = state) do
    GenServer.reply(from, {:ok, data})
    {:noreply, %{state | reader: nil}}
  end

  def handle_info({:deliver, data}, state),
    do: {:noreply, %{state | buffer: state.buffer <> data}}

  def handle_info(:peer_closed, %{active: true} = state) do
    send(state.owner, {:tcp_closed, self()})
    {:noreply, %{state | peer_closed: true}}
  end

  def handle_info(:peer_closed, %{reader: {from, _reference}} = state) do
    GenServer.reply(from, {:error, :closed})
    {:noreply, %{state | peer_closed: true, reader: nil}}
  end

  def handle_info(:peer_closed, state), do: {:noreply, %{state | peer_closed: true}}

  def handle_info({:read_timeout, reference}, %{reader: {from, reference}} = state) do
    GenServer.reply(from, {:error, :timeout})
    {:noreply, %{state | reader: nil}}
  end

  def handle_info({:DOWN, monitor, :process, _owner, _reason}, %{monitor: monitor} = state),
    do: {:stop, :normal, hang_up(state)}

  def handle_info(_message, state), do: {:noreply, state}

  defp call(socket, request, timeout) do
    GenServer.call(socket, request, timeout)
  catch
    :exit, {reason, _call} when reason in [:noproc, :normal] -> {:error, :closed}
  end

  defp read_deadline(:infinity), do: :infinity
  defp read_deadline(timeout), do: timeout + 5_000

  defp schedule_read_timeout(_reference, :infinity), do: :ok

  defp schedule_read_timeout(reference, timeout) do
    Process.send_after(self(), {:read_timeout, reference}, timeout)
    :ok
  end

  defp set_active(true, %{active: false} = state) do
    if state.buffer != "", do: send(state.owner, {:tcp, self(), state.buffer})
    if state.peer_closed, do: send(state.owner, {:tcp_closed, self()})
    %{state | active: true, buffer: ""}
  end

  defp set_active(active, state), do: %{state | active: active}

  defp hang_up(%{peer: nil} = state), do: state

  defp hang_up(state) do
    send(state.peer, :peer_closed)
    state
  end
end
