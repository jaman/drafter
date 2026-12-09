defmodule Drafter.Transport.TCP do
  @moduledoc """
  The socket calls `Drafter.Server.start_telnet/2` makes, on the module chosen by its
  `:tcp` option. `Drafter.Transport.GenTCP`, over `:gen_tcp`, is the default.

  Each function takes and returns what its `:gen_tcp` namesake does (`setopts/2` is
  `:inet.setopts/2`'s). The telnet server listens with `[:binary, {:packet, :raw},
  {:active, false}, {:reuseaddr, true}]`, sets `{:active, true}` and `{:active,
  false}` on accepted sockets, reads a passive socket with `recv(socket, 0,
  timeout)`, and sets `{:linger, {true, seconds}}` before closing.

  A socket in active mode sends its controlling process `{:tcp, socket, data}` for
  each read, then `{:tcp_closed, socket}` when the peer closes, or `{:tcp_error,
  socket, reason}`. A socket closes when its controlling process exits.
  """

  @typedoc "A listening or connected socket."
  @type socket :: term()

  @doc "Listen on `port`."
  @callback listen(port :: :inet.port_number(), options :: [term()]) ::
              {:ok, socket()} | {:error, term()}

  @doc "Wait for a connection on a listening socket; the caller controls the socket returned."
  @callback accept(listen_socket :: socket()) :: {:ok, socket()} | {:error, term()}

  @doc "Give `socket` to `pid`, which then receives its messages. Only its current controller may."
  @callback controlling_process(socket(), pid :: pid()) :: :ok | {:error, term()}

  @doc "Send `data` to the peer."
  @callback send(socket(), data :: iodata()) :: :ok | {:error, term()}

  @doc "Read what a passive socket has, waiting up to `timeout` for something to arrive."
  @callback recv(socket(), length :: non_neg_integer(), timeout :: timeout()) ::
              {:ok, binary()} | {:error, term()}

  @doc "Set socket options, such as `:active`."
  @callback setopts(socket(), options :: [term()]) :: :ok | {:error, term()}

  @doc "Close the socket."
  @callback close(socket()) :: :ok
end
