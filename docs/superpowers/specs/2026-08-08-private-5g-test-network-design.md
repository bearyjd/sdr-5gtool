# Private Self-Hosted 5G/LTE Test Network — Design

## Purpose

A private, self-hosted 5G (SA) test network — core + RAN + UE — run entirely by
one operator (the researcher) against their own subscribers, for hands-on
protocol research: RRC connection setup, paging, authentication/AKA, and
related layers beyond broadcast. No connection to, interception of, or
interference with any commercial carrier network.

Hardware on hand: none. The target host is native Linux, which supports
Docker networking for the simulation and direct USB access for later SDR tests.

## Scope & Phasing

This is one design covering three phases around one Docker Compose
topology. Only phase 1 is implemented (in `lab/`); switching the same
topology to real radios by config flag is deferred until radios exist:

1. **ZMQ simulation** — core + gNB + UE all in software, no RF hardware,
   zero regulatory surface. Fastest iteration for protocol logic.
   Implemented in `lab/` (see `lab/README.md`).
2. **Coax-connected real-RF validation** — same stack, gNB and UE each driven
   by its own SDR over a direct coax + attenuator connection (no antennas, no
   radiation). Validates the actual SDR TX/RX chain, gain, and timing
   without touching spectrum regulation.
3. **Over-the-air (OTA)** — antennas attached, actual radiation. Gated on
   regulatory status (see below); not part of the initial build-out.

Each phase reuses the same core network and subscriber database; only the
RAN/UE transport changes.

## Component Choices

### Core network: Open5GS

Open5GS is the pick, for the 5G-SA-first path:
- Single codebase covers both 5GC and EPC, so a later LTE detour doesn't
  require a different core.
- MongoDB-backed subscriber store with a WebUI and REST API — this is the
  practical provisioning path for test IMSIs/keys (see below).
- Actively maintained, large community, this is also what the srsRAN Project's
  (now OCUDU's) 5G SA documentation pairs against as the reference core.
  OCUDU does not currently ship a competing core for 5G SA (srsEPC exists for legacy
  4G-only setups but isn't a live alternative once you're on the 5G SA
  path chosen here), so this isn't an either/or decision for this project.

### RAN: OCUDU gNB

Note: the srsRAN Project repository was archived on 2026-06-01; its successor
is OCUDU (gitlab.com/ocudu/ocudu, docs: docs.ocudu.org). Config and docker
references below use the `ocudu/docker` layout.

Uses the `zmq` driver for simulation (phase 1) and, for real hardware
(phases 2–3), is planned to use the `uhd` driver with a USRP B210 — same gNB
codebase, different RF backend. OCUDU's installation guide lists UHD
(v4.6.0.0) and ZMQ as its only supported RF drivers
(https://docs.ocudu.org/user_manual/installation/). The `lab/` gNB image is
built with ZeroMQ and without UHD, so hardware use needs a different build as
well as a different config.

### UE: srsUE (5G NR)

Software UE simulator for phases 1 and 2. A real modem + physical
programmable SIM is a deliberately deferred future swap, not designed in
now — when that happens, the changes are: (a) subscriber credentials move
from Open5GS WebUI + srsUE config file to a physically-programmed USIM,
and (b) the UE process moves from a container to real hardware attached to
the RAN over the air or via a shielded coupler. Nothing else in this
design changes.

**Phase 2 hardware (planning candidate):** two Ettus USRP B210s, one for the
OCUDU gNB and one for srsUE. Nothing has been bought, and nothing should be
bought before it is needed. The OCUDU srsUE tutorial uses two B210s over USB 3
with the `uhd` driver on both sides, in an over-the-air setup
(https://docs.ocudu.org/tutorials/srsue/). It calls an external 10 MHz
reference or GPSDO ideal but not strictly required, and its B210 config
examples select an external clock. The `lab/` srsUE image is also built without
UHD.

Unverified, to check before any purchase:
- The same two-B210 pairing over coax; the tutorial does not document a cabled
  setup.
- Whether the cabled setup needs the external reference.
- The attenuation value. The srsRAN 4G srsUE guide says to use at least 30 dB
  on cabled USRP connections
  (https://docs.srsran.com/projects/4g/en/latest/usermanuals/source/srsue/source/2_ue_getstarted.html),
  but this has not been checked for this gNB/UE pairing or against the B210's
  input limits.
- The UHD version for srsUE. The srsRAN 4G installation guide recommends
  3.9.7 or 3.15
  (https://docs.srsran.com/projects/4g/en/latest/general/source/1_installation.html),
  while OCUDU lists 4.6.0.0.
- Whether the target host sustains real-time operation with both radios.

## Subscriber Provisioning

- Use the 3GPP-reserved test PLMN (MCC 001 / MNC 01) so test subscriber
  identifiers can never collide with a real operator's PLMN, including any
  Somali carrier's.
- Generate test IMSI / Ki (subscriber key) / OPc (operator variant key) per
  subscriber via the Open5GS WebUI (or a small reproducible script using
  `openssl` for anyone who wants deterministic test vectors under version
  control).
- srsUE reads IMSI/Ki/OPc directly from its config file — no physical SIM
  required for phases 1–2.
- The phase-1 lab provisions its single subscriber at startup from
  `lab/core.env`, using a public test vector that matches `lab/ue.conf`.

## RF Containment & Regulatory Status

Somalia's telecom regulator is the National Communications Authority
(NCA), operating under the Communications Act (passed 2012, signed into
law 2017). The NCA plans and manages spectrum, and its Spectrum Licensing
Regulation (2022) governs frequency assignment. Somalia's first spectrum
license went to Hormuud Telecom, covering 700MHz, 800MHz, 900MHz, 1.8GHz,
2.1GHz, 2.3GHz, 2.6GHz, and 3.5GHz — bands that overlap heavily with
common LTE/5G NR band plans. No publicly documented experimental/
test-license class (no FCC Part 15 equivalent) was found for Somalia as of
this writing.

The researcher holds a government-issued mandate to explore new-network
deployment, but as of this design it is broad/general — specific bands,
power limits, and geographic area are not yet defined in writing, and it
is not yet confirmed to be issued by or coordinated with the NCA
specifically (the body that actually controls spectrum per the above).

Given that, RF containment is phased to match actual authorization status,
not assumed authorization:

- **Phase 1 (ZMQ):** No RF hardware involved. No regulatory dependency at
  all — always safe to run regardless of licensing status.
- **Phase 2 (coax/attenuator):** Direct cable connections between the TX and
  RX ports of the two SDRs (gNB TX to UE RX, UE TX to gNB RX), attenuated into
  the devices' safe/linear range, no antennas attached, no radiation. This
  validates the real hardware signal chain (modulation, RF front end, timing)
  without engaging spectrum regulation at all — treated as the default and
  sufficient "confirm the equipment works" step, matching the original goal.
- **Phase 3 (OTA) — explicitly gated, not scheduled:**
  - *Current state:* not authorized to transmit over the air. The general
    mandate does not yet specify bands/power/area, and Somalia's common
    cellular bands are already licensed to at least one live commercial
    operator — transmitting there risks real interference with a
    production network.
  - *Unlock condition:* once the mandate is formalized in writing with
    specific bands, power limits, and geographic scope — ideally directly
    from or coordinated with the NCA — OTA testing becomes a concrete next
    phase. At that point, re-check the confirmed parameters against NCA's
    published Spectrum Licensing Regulation and prefer bands clear of
    Hormuud's (and any other operator's) licensed allocations to minimize
    interference risk even where technically authorized.
  - This design deliberately does not implement or schedule any OTA step;
    it only reserves the phase-3 slot in the planned Compose topology (see
    below) for whenever the unlock condition above is met.

## Docker Compose Topology

Implemented for phase 1 (`lab/compose.yaml`):
- Three services: `core` (Open5GS, using MongoDB at a loopback address), `gnb`
  (OCUDU), and `ue` (srsUE), on an internal network with fixed addresses and no
  published ports. There is no separate WebUI service, but the upstream core
  image entrypoint still starts the Open5GS WebUI, with default credentials,
  inside `core`. The lab provisions its subscriber through `lab/core.env`.
- gNB and UE configs point at each other over `tcp://` sockets (ZeroMQ
  transport).
- `lab/smoke_test.sh` checks that srsUE acquires its address and can ping the
  core's gateway through its tunnel.

Deferred until radios exist (not implemented):
- A single env var, `RF_MODE=zmq|uhd`, selecting which RAN and UE config files
  are mounted in, with the core stack running identically in either mode.
  - `zmq` — the phase-1 transport.
  - `uhd` — gNB and UE configs each point at their own B210 via USB
    passthrough. Phase 2 (coax) and phase 3 (OTA) share this mode; the only
    difference between them is whether antennas are physically attached, which
    is outside Docker's control and called out as a manual runbook step, not a
    config value.
- Compose profiles (`sim` / `hw`) gating which containers start, so
  `docker compose --profile sim up` never touches a radio and
  `docker compose --profile hw up` requires the devices to be present.
- UHD-enabled gNB and srsUE image builds.

## Research / Learning Path

1. ZMQ simulation: bring up core + gNB + UE (`lab/`), verify basic
   registration/attach end-to-end.
2. Still in ZMQ: exercise AKA in detail (this is where most of the
   protocol-research value is, and it's available in simulation). srsUE NR
   cannot receive paging (release_23_11 leaves it unimplemented), so paging
   needs a different UE whose support is still to be verified.
3. Coax-connected real-RF validation, once radios exist: repeat the same
   registration flow over the physical SDR chain, confirm timing/gain settings
   hold up against real hardware.
4. Once 2+ cells are available, explore handover. srsUE does not support
   handover (see https://docs.ocudu.org/tutorials/srsue), so this step needs a
   different UE:
   - In simulation, OAI nrUE over ZMQ is the only candidate, and it is
     unverified for handover.
   - A COTS UE following the OCUDU intra-gNB handover tutorial
     (https://docs.ocudu.org/tutorials/handover/) is not available in
     simulation. It needs real radio hardware with two independent RF chains
     (the tutorial uses an X310; a B200-series USRP, including the B210
     planned for phase 2, is unsuitable). It also needs either the phase-3
     unlock or a separately verified cabled or shielded setup.
5. OTA: deferred until the phase-3 unlock condition above is met.

## Testing

- Phase 1 is the primary test environment — the srsUE protocol flows
  (attach/registration, AKA) get validated here first since it's fast to
  iterate and requires no hardware. Paging and handover are not validated with
  srsUE (unsupported); see learning-path steps 2 and 4.
- Phase 2 (deferred until radios exist) is a hardware-chain smoke test, not a
  protocol test: same flows, same expected outcomes as phase 1, just
  confirming the SDR path doesn't introduce timing/gain issues that break
  what already worked in simulation.
- No automated CI is in scope for this lab — it's a manual research
  environment, not a shipped product.
