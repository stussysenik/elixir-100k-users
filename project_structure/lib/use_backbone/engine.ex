defmodule UseBackbone.Engine do
  @moduledoc """
  The core orchestration logic for the Universal State Engine (USE).

  This module acts as the "Brain" of the Tier 2 Orchestration Layer. It is responsible for:
  1. Receiving incoming envelopes from the Ingress Layer.
  2. Resolving the `stream_id` via the `UseBackbone.Registry`.
  3. Spawning new Feature Workers (Tier 3) if a stream does not exist.
  4. Dispatching payloads to existing workers via `Phoenix.PubSub`.

  The Engine is designed to be stateless, delegating all state management to the 
  specialized GenServers in the Execution Layer.
  """

  @doc """
  Processes an incoming USE Envelope.

  ## Parameters
    - `envelope`: A map representing the decoded `USE Envelope` structure.
      - `:type_id` (integer): The Profile type (0x01, 0x02, or 0x03).
      - `:stream_id` (string/binary): The unique identifier for the feature stream.
      - `:priority` (integer): QoS level for routing.
      - `:payload` (binary): The actual data payload.

  ## Returns
    - `:ok` if the packet was successfully routed or a worker was spawned.
    - `{:error, reason}` if the packet could not be processed.
  """
  @spec process_envelope(map()) :: :ok | {:error, any()}
  def process_envelope(%{type_id: type, stream_id: stream_id, priority: priority} = envelope) do
    case UseBackbone.Registry.get_worker(stream_id) do
      {:ok, pid} ->
        dispatch_to_worker(pid, envelope, priority)

      {:error, :not_found} ->
        spawn_new_worker(stream_id, type, envelope, priority)
    end
  end

  @doc """
  Internal function to dispatch a payload to an existing worker via PubSub.

  ## Parameters
    - `pid`: The PID of the target Feature Worker.
    - `envelope`: The full envelope containing the payload.
    - `priority`: The priority level used for routing logic.
  """
  defp dispatch_to_worker(pid, %{payload: payload} = envelope, _priority) do
    # In a real implementation, we would use Phoenix.PubSub to broadcast 
    # to all subscribers of this stream_id. For now, we send directly to the pid.
    send(pid, {:use_envelope, envelope})
    :ok
  end

  @doc """
  Internal function to spawn a new Feature Worker for a new stream.

  ## Parameters
    - `stream_id`: The unique identifier for the new stream.
    - `type`: The Profile type (A, B, or C).
    - `envelope`: The initial envelope that triggered the creation.
    - `priority`: The priority of the triggering event.
  """
  defp spawn_new_worker(stream_id, type, envelope, priority) do
    # This is where we would implement the logic to choose which 
    # GenServer module to spawn based on the type (A, B, or C).
    # For this prototype, we will assume a generic worker.
    
    case UseBackbone.Worker.Generic.start_link(stream_id, type) do
      {:ok, pid} ->
        UseBackbone.Registry.register_worker(stream_id, pid)
        dispatch_to_worker(pid, envelope, priority)

      {:error, reason} ->
        {:error, reason}
    end
  end
end
