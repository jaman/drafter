defmodule Drafter.Transport.GenTCP do
  @moduledoc "`Drafter.Transport.TCP` over the operating system's sockets, through `:gen_tcp` and `:inet`."

  @behaviour Drafter.Transport.TCP

  import Kernel, except: [send: 2]

  @impl true
  def listen(port, options), do: :gen_tcp.listen(port, options)

  @impl true
  def accept(listen_socket), do: :gen_tcp.accept(listen_socket)

  @impl true
  def controlling_process(socket, pid), do: :gen_tcp.controlling_process(socket, pid)

  @impl true
  def send(socket, data), do: :gen_tcp.send(socket, data)

  @impl true
  def recv(socket, length, timeout), do: :gen_tcp.recv(socket, length, timeout)

  @impl true
  def setopts(socket, options), do: :inet.setopts(socket, options)

  @impl true
  def close(socket), do: :gen_tcp.close(socket)
end
