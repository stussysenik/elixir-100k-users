# Data Protocol Specification: The USE Envelope

To achieve universal applicability, the Universal State Engine (USE) utilizes a unified "Envelope" structure. This allows the orchestration layer to remain agnostic of the payload content while providing enough metadata for efficient routing and prioritization.

## 1. The Unified Envelope Structure

Every packet sent through the backbone follows this binary-optimized structure:

| Field | Type | Size | Description |
| :--- | :--- | :--- | :--- |
| `version` | UInt8 | 1 Byte | Protocol version for backward compatibility. |
| `type_id` | UInt8 | 1 Byte | Identifies the Profile (0x01=A, 0x02=B, 0x03=C). |
| `priority` | UInt8 | 1 Byte | QoS level (0 = Best Effort, 255 = Critical/Real-time). |
| `stream_id` | UUID/Bin | Variable | The unique identifier for the feature/room/session. |
| `payload_len`| UInt32 | 4 Bytes | Length of the following payload. |
| `payload` | Binary | Variable | The actual state data (The "Payload"). |

## 2. Profile Implementation Details

### Profile A: Discrete Events (The "Event" Mode)
* **Payload Format:** Small, structured key-value pairs (e.g., MessagePack).
* **Example:** `{"action": "like", "target_id": "photo_123"}`
* **Goal:** Minimize overhead to allow millions of concurrent events.

### Profile B: Continuous Telemetry (The "Stream" Mode)
* **Payload Format:** Fixed-width binary buffers or Protobuf.
* **Example:** A sequence of `float32` values representing X, Y, Z coordinates for 60fps movement.
* **Goal:** High throughput with minimal parsing latency.

### Profile C: Heavy Blobs (The "Fragment" Mode)
* **Payload Format:** Chunked binary fragments.
* **Mechanism:** Large files are broken into `payload_len` chunks, each wrapped in an Envelope with a `sequence_id`. The engine orchestrates the delivery of these fragments to ensure integrity.
* **Goal:** Reliable delivery of large data without blocking the processing of Profile A/B packets.

## 3. Routing Logic (The "Brain")
The Backbone's Registry will use the `type_id` and `stream_id` to route the packet:
1. **Lookup:** Find the `pid` associated with `stream_id`.
2. **Dispatch:** Send the binary envelope directly to the target process.
3. **Priority Queueing:** If `priority` is high, bypass standard buffers to ensure immediate delivery.

## 4. Verification Metric
The protocol is successful if:
* The overhead of the Envelope (Header) remains < 10% of the total packet size for Profile A.
* The engine can parse and route a Profile B packet in < 1ms on a single core.
