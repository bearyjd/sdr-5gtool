# Phase 1 ZeroMQ lab

Run one Open5GS core, one OCUDU gNB, and one srsUE instance over simulated RF.
The lab uses test PLMN `001/01`, TAC `7`, and a single software subscriber.
Open5GS provisions the matching public test vector from `core.env` at startup.
The containers share an internal container network with no published ports.

Use a native Linux host with SCTP and `/dev/net/tun`. The smoke test has passed
with rootless Podman 5.7.0 and `podman-compose` 1.5.0. During teardown, Podman
can print `rootless netns: kill network process: permission denied`. The Docker
Engine with Docker Compose v2 path, including the Docker commands below, is
untested.
The Open5GS reference image uses a privileged container to set up its network
devices. The first run builds all three images and needs network access to
upstream repositories and package registries. To adjust build parallelism, set
`LAB_BUILD_JOBS` (defaults to `8` for the gNB and `2` for the other images).

For Podman, install Git on the host. From the repository root, select the
runtime explicitly:

```bash
LAB_RUNTIME=podman ./lab/smoke_test.sh
```

In this mode the script makes `podman compose` use `podman-compose`, even if
`docker-compose` is also installed.

Without `LAB_RUNTIME`, the script uses Docker (untested):

```bash
./lab/smoke_test.sh
```

The test requires srsUE to acquire `10.45.1.2` on `tun_srsue` and ping
`10.45.1.1` through that interface. It prints service status and recent logs on
failure and removes its containers and network on exit. It keeps the images,
tagged `localhost/sdr-5gtool/{core,gnb,ue}:lab`, so later runs reuse those tags.
A rebuild that changes an image can leave the old one behind untagged. Stop any
other copy of the lab first because the services use fixed addresses.

For interactive debugging with Docker Compose (untested), start and stop the lab
with:

```bash
docker compose -f lab/compose.yaml up --build
docker compose -f lab/compose.yaml down
```

The [OCUDU srsUE tutorial](https://docs.ocudu.org/tutorials/srsue/) provides
the 10 MHz ZeroMQ configuration and the matching subscriber settings. Compose
builds Open5GS and the gNB from a pinned
[OCUDU revision](https://github.com/ocudu/ocudu/commit/76a15775c97010b58276f3cd8aed433620cdcce9)
with a single TAC. The gNB builds with ZeroMQ and disables hardware radio
drivers. The lab supplies its own UPF tunnel setup to create one `ogstun`
interface for the single subscriber subnet.
