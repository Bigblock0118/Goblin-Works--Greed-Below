# Decision 003 — Quarry Fixture, Scope Cut Priority & 4-Player Co-op Network Model

**Decision date:** 2026-12-31 · **Updated:** 2027-01-01, terrain is no longer the first thing to cut
**Status:** Locked for `M0`–`M4` (Quarry fixture figures remain provisional until first playtest review, kept synced with [The Goblin Quarry](../quarry-test.md))
**Related:** [ROADMAP](../../ROADMAP.md) · [The Goblin Quarry](../quarry-test.md) · [M3 Quarry Vertical Slice](../roadmap/m3-quarry-vertical-slice.md) · [M4 Shared World & Co-op](../roadmap/m4-shared-world-and-coop.md)

---

## 1. Answer to PR #1 Question 2

> *Does the quarry leave enough freedom for a third solution beyond a lift and a ramp?*

**Yes, by design.** The rim notice (*"Get the iron up here. How is your problem."*) and acceptance test grade **only delivered ingots at the upper receiving chest** — never machine topology. Beyond a **batch lift** and a **continuous uphill slat-belt ramp**, valid third solutions include an angled **rail/skipway tram**, a **counterweighted hoist-and-chute hybrid**, or a **multi-stage terraced bucket/tipper relay**.

## 2. Answer to PR #1 Question 3

> *What should we shrink first if editable terrain, moving assemblies or co-op exceed the prototype budget?*

**Shrink the detail of the land first, never where players can dig.** The first answer was to keep digging inside bounded quarries. Since 2027-01-01, digging anywhere is a pillar of the game, next to **freeform moving assemblies** and **host-authoritative co-op**. [Decision 004](004-dig-anywhere.md) has the new order of cuts.

## 3. Locked M3 Quarry Fixture & Conservation Math

Synced with [The Goblin Quarry](../quarry-test.md):

- **Geometry:** `12 m` vertical rise, exposed iron vein, smooth SDF land that can be dug across the whole quarry map, fixed stream PTO, empty rim receiving chest, editable starter kit + optional editable example.
- **Starting fixture (reset after dry runs):** `60` accessible raw ore, `30` charcoal in smelter, empty buffers, `0` delivered ingots.
- **Processing rates & recipes:**
  - Powered miner: `12 ore/min`
  - Ore crusher: `12 ore/min` (`1 raw ore -> 1 crushed ore`)
  - Charcoal smelter: `6 ingots/min` (`2 crushed ore + 1 charcoal -> 1 ingot`)
- **Pass threshold:** `>= 20 ingots` delivered to the upper chest within `5 minutes` (`300 s`) unattended (`4 ingots/min` average vs. ideal `6 ingots/min`; minimum consumption `40 ore` + `20 charcoal`). No credit for the same ingot crossing twice.
- **Conservation invariant (`WorldLedger`):** Every physics tick satisfies:

  `ore_in_deposit + raw_in_machines_and_transit + crushed_in_machines_and_transit + loose_ore + 2 * (ingots_in_transit_and_storage) == 60`

  *(Charcoal charged on ingot completion, or tracked explicitly in a `reserved_fuel` bucket.)*

## 4. Co-op Networking Model (4-Player Target)

- **Topology:** **4-player host-authoritative listen server** using Godot's built-in `ENetMultiplayerPeer`.
- **Command flow:** Clients never mutate world state directly. Every action sends a serializable `BuildCommand` or `ControlCommand` to the host's `WorldAuthority`; the host validates, applies atomically, persists to `WorldLedger`, and replicates the accepted delta + revision ID to all connected peers.
- **Per-assembly edit locks:** While Player A drags or edits Assembly X, only Assembly X carries a soft lock showing Player A's builder badge. Players B, C, and D continue building and operating unrelated machinery without interruption.
- **Conflict resolution:** Simultaneous commands (for example, edit stop vs. start lift) are ordered strictly by host receipt sequence; rejected stale commands return a deterministic notice and never diverge client state.
- **Reconnection & join-in-progress:** Late joiners and reconnecting peers receive a full authoritative snapshot (sparse SDF terrain deltas + assemblies + actuator phases + `WorldLedger` state hash) and assert matching hashes before unlocking input.
- **Moving deck replication:** Host runs authoritative actuator phase (`height`/`angle`, `velocity`, `status`); clients interpolate smoothly using `sync_to_physics = true` on local deck proxies so standing passengers remain jitter-free.
