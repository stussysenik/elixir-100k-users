# System Architecture Specification: The USE Backbone

This document defines the structural orchestration of the Universal State Engine (USE). It describes how the BEAM processes are organized to handle Profiles A, B, and C with maximum density and minimum latency.

## 1. The Three-Tier Hierarchy

The architecture is organized into three distinct layers of responsibility:

### Tier 1: The Ingress Layer (Connection Management)
* **Component:** Phoenix Channels / WebSockets.
* **Responsibility:** Maintaining the physical TCP/WebSocket connection with the client.
* **Logic:** This layer is strictly "dumb." It does not process business logic; it only unwraps the `USE Envelope` and identifies the `stream_id`.

### Tier 2: The Orchestration Layer (The Routing Brain)
* **Component:** `Registry` + `Phoenix.PubSub`.
* **Responsibility:** Mapping a `stream_id` to a specific running process (`pid`).
* **Logic:** 
    * When an envelope arrives, the Ingress Layer queries the `Registry`.
    * If a process exists for that `stream_id`, the packet is dispatched via `PubSub`.
    * If no process exists, the Orchestrator triggers the "Spawning Logic" (see Tier 3).

### Tier 3: The Execution Layer (The Feature Workers)
* **Component:** Specialized `GenServer` instances.
* **Responsibility:** Managing the actual state of a specific feature (e.g., a Chat Room, a Game Lobby, or a Video Stream Fragmenter).
* **Logic:** These processes are ephemeral. They hold the "Source of Truth" for their specific `stream_id`.

## 2. Handling the Profiles (The Logic Flow)

### Profile A (Discrete) - The "Event" Flow
1. Client sends `Envelope(type: 0x01, stream_id: "chat_1")`.
2. Ingress Layer finds `pid` for `"chat_1"` in `Registry`.
3. `PubSub` broadcasts the payload to all connected clients subscribed to `"chat_1"`.

### Profile B (Continuous) - The "Telemetry" Flow
1. Client sends high-frequency `Envelope(type: 0x02, stream_id: "player_pos")`.
2. Ingress Layer performs a "Fast-Path" dispatch.
3. To prevent congestion, the Execution Layer implements **Conflation**: if multiple updates arrive before the next broadcast cycle, only the latest state is sent to subscribers.

### Profile C (Heavy) - The "Fragment" Flow
1. Client sends `Envelope(type: 0x03, stream_id: "video_chunk", sequence: 1)`.
2. The Execution Layer receives fragments and buffers them in a temporary `ETS` (Erlang Term Storage) table.
3. Once the full payload is reconstructed or reaches a threshold, it is committed to persistent storage or broadcasted as a complete unit.

## 3. Scalability & Fault Tolerance

### Horizontal Scaling (The Cluster Expansion)
* Using `libcluster`, new nodes join the cluster and register themselves with the global `Registry`.
* The `stream_id` becomes globally addressable; a client on Node A can send an event to a process living on Node B.

### Self-Healing (The Supervision Tree)
* Every Feature Worker is part of a `Supervisor` tree.
* If a worker crashes due to a malformed Profile C payload, the Supervisor restarts it. The Ingress Layer remains unaffected, ensuring the "Blast Radius" is contained.

## 4. Hardware Optimization Strategy
* **Memory:** Use `ETS` for large-scale state storage to keep the BEAM heap small and GC (Garbage Collection) pauses minimal.
* **CPU:** Utilize `Phoenix.PubSub`'s optimized broadcast mechanism to minimize context switching during high-concurrency events.
