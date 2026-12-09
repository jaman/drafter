defmodule Drafter.TestSupport.FakeSSHTerminal do
  @moduledoc """
  The client's terminal on an ssh shell channel with a pty, held in memory. It is an
  io server that runs a daemon's `:shell` function the way `:ssh` and OTP's `group`
  do: the function is called in this process with this process as group leader, so
  the session process it starts reads and writes here.

  What the session writes arrives at the process that called `open/3` as
  `{FakeSSHTerminal, terminal, {:data, binary}}`, and `type/2` is what it reads.
  When the session process exits, that process receives `{FakeSSHTerminal, terminal,
  :closed}`. `close/1`, or the opening process exiting, drops the connection: as
  `group` does when its channel goes, the session process is killed if it is waiting
  for input.

      {:ok, terminal} = FakeSSHTerminal.open(shell, "admin")
      :ok = FakeSSHTerminal.type(terminal, "q")
  """

  use GenServer

  @type option ::
          {:peer, {:inet.ip_address(), :inet.port_number()}}
          | {:size, {pos_integer(), pos_integer()}}

  @doc """
  Open a shell as `user` with `shell`, a function of the username (a charlist) and
  the peer's `{address, port}` that returns the session's pid.

  ## Options

    * `:peer` - the client's address and port. Default `{{127, 0, 0, 1}, 50_000}`.
    * `:size` - the pty's `{columns, rows}`. Default `{80, 24}`.
  """
  @spec open((charlist(), term() -> pid()), String.t(), [option()]) :: {:ok, pid()}
  def open(shell, user, options \\ []) do
    GenServer.start(__MODULE__, {self(), shell, user, options})
  end

  @doc "Send `bytes` from the client, as typed."
  @spec type(pid(), binary()) :: :ok
  def type(terminal, bytes), do: GenServer.call(terminal, {:type, bytes})

  @doc "Drop the connection from the client's side."
  @spec close(pid()) :: :ok
  def close(terminal), do: GenServer.stop(terminal)

  @impl true
  def init({client, shell, user, options}) do
    Process.flag(:trap_exit, true)
    Process.monitor(client)
    {columns, rows} = Keyword.get(options, :size, {80, 24})
    peer = Keyword.get(options, :peer, {{127, 0, 0, 1}, 50_000})

    {:ok,
     %{
       client: client,
       session: run_shell(shell, to_charlist(user), peer),
       columns: columns,
       rows: rows,
       binary: false,
       input: "",
       reader: nil
     }}
  end

  @impl true
  def handle_call({:type, bytes}, _from, state) do
    {:reply, :ok, serve_input(%{state | input: state.input <> bytes})}
  end

  @impl true
  def handle_info({:io_request, from, reply_as, request}, state) do
    {:noreply, io_request(request, {from, reply_as}, state)}
  end

  def handle_info({:EXIT, session, _reason}, %{session: session} = state) do
    send(state.client, {__MODULE__, self(), :closed})
    {:stop, :normal, state}
  end

  def handle_info({:DOWN, _monitor, :process, client, _reason}, %{client: client} = state),
    do: {:stop, :normal, state}

  def handle_info(_message, state), do: {:noreply, state}

  @impl true
  def terminate(_reason, %{reader: {_reply_to, _count}, session: session}),
    do: Process.exit(session, :kill)

  def terminate(_reason, _state), do: :ok

  defp run_shell(shell, user, peer) do
    leader = Process.group_leader()
    Process.group_leader(self(), self())
    session = shell.(user, peer)
    Process.group_leader(self(), leader)
    true = is_pid(session)
    Process.link(session)
    session
  end

  defp io_request({:put_chars, encoding, chars}, reply_to, state) do
    send(
      state.client,
      {__MODULE__, self(), {:data, :unicode.characters_to_binary(chars, encoding)}}
    )

    reply(reply_to, :ok, state)
  end

  defp io_request({:get_chars, _encoding, _prompt, count}, reply_to, state),
    do: serve_input(%{state | reader: {reply_to, count}})

  defp io_request({:get_geometry, :columns}, reply_to, state),
    do: reply(reply_to, state.columns, state)

  defp io_request({:get_geometry, :rows}, reply_to, state),
    do: reply(reply_to, state.rows, state)

  defp io_request({:setopts, options}, reply_to, state) do
    reply(reply_to, :ok, %{state | binary: Enum.reduce(options, state.binary, &binary_mode/2)})
  end

  defp io_request(_request, reply_to, state), do: reply(reply_to, {:error, :request}, state)

  defp serve_input(%{reader: {reply_to, count}, input: input} = state) when input != "" do
    taken = min(count, byte_size(input))
    <<chars::binary-size(^taken), rest::binary>> = input
    reply(reply_to, read_as(chars, state.binary), %{state | reader: nil, input: rest})
  end

  defp serve_input(state), do: state

  defp read_as(bytes, true), do: bytes
  defp read_as(bytes, false), do: :binary.bin_to_list(bytes)

  defp binary_mode(:binary, _binary), do: true
  defp binary_mode(:list, _binary), do: false
  defp binary_mode({:binary, binary}, _current), do: binary
  defp binary_mode(_option, binary), do: binary

  defp reply({from, reply_as}, value, state) do
    send(from, {:io_reply, reply_as, value})
    state
  end
end
