# Changelog

All notable changes to Whalebridge are documented in this file.

## [Unreleased]

### Added
- Containers with a restart policy now survive a restart of Whalebridge's daemon (quitting and relaunching Whalebridge, or the daemon exiting): one still running is picked up again, and a stopped one is started if its policy says to, as Docker does when its daemon restarts. A container stopped with `docker stop` stays stopped under `unless-stopped`, and its exit code and restart count are kept (socktainer#460, socktainer#534).
- On Apple silicon with Rosetta installed, every container can now run x86_64 binaries, not only `linux/amd64` ones, as under Docker Desktop. An arm64 BuildKit or Dagger engine container now runs `--platform linux/amd64` steps under Rosetta instead of its bundled QEMU; recreate an existing buildx builder (`docker buildx rm`, then `docker buildx create`) to pick this up (socktainer#571).
- Containers now have an empty `/.dockerenv`, so tools that check for it know they're in a container (socktainer#526). Existing containers get it when recreated.
- `docker run --tmpfs` and Compose's `tmpfs:` now mount a tmpfs; before, the data went to the container's disk (socktainer#531). `--security-opt systempaths=unconfined` and the API's `MaskedPaths` and `ReadonlyPaths` are honored too (socktainer#527), and a `--privileged` container no longer gets the default `/proc` masks (socktainer#569).
- Numeric `--group-add` values are applied as supplementary groups (socktainer#572).

### Changed
- Whalebridge now requires Apple's container runtime 1.8.x. A Whalebridge with 1.7.x installed reports it as too old and offers to download and install Apple's signed 1.8 installer, as it does for any outdated runtime. Once 1.8 is installed, Whalebridge restarts Apple's container services, which stops any running containers; start them again afterwards. Existing containers, images and volumes are kept. 1.8 fixes several security issues in how the runtime reads and writes container filesystems, including one where `container export` could include process memory in the archive. The recommended kernel is unchanged from 1.7.
- Updated the bundled socktainer daemon to v1.8.0, built against Apple's container runtime 1.8.0. It includes the 1.7.1 bump 0.8.0 patched in locally (socktainer#516), so that patch is dropped.

### Fixed
- A `--rm` container whose start failed was left behind instead of removed (socktainer#575).
- An explicit entrypoint with an empty command (Compose's `command: []`) ran the image's `CMD` instead of no arguments, unlike Docker. This broke devcontainers and DevPod with `overrideCommand: true` (socktainer#555).
- `docker image inspect repo@sha256:<digest>` couldn't find the image (socktainer#522). An amd64-only image (SQL Server's, for one) ran under Rosetta when first pulled but failed every later `docker run` once it was in the local store (socktainer#539).
- Loading several images at once could lose some of their tags (socktainer#545).
- A named volume holding data could be wiped the next time a container using it was created, if its root had a `lost+found` directory (after an `e2fsck`, for example). Only a freshly created, empty volume is cleaned up that way now (socktainer#551).
- `docker cp` into a running container reset each file's owner and modification time (socktainer#515), and rejected a compressed archive sent through the API (socktainer#523).
- `docker network connect --alias` ignored the aliases (socktainer#513), and `docker network prune` left them behind (socktainer#532). `docker network inspect` listed a network's containers by name instead of by container ID, so a client looking a container up there by ID never found it (socktainer#542).
- `docker inspect` reported an empty `StartedAt` and `FinishedAt` for a container that hadn't started or finished, where Docker reports its zero time; Go clients failed to decode it, which made the .NET Aspire orchestrator recreate containers it had just created (socktainer#530). The daemon also crashed inspecting a container with one port published on two host ports (socktainer#568).
- A healthcheck with `retries: 0` marked a container unhealthy after its first failed probe; as with Docker, 0 now means the default of 3 (socktainer#565).
- An `on-failure` restart policy restarted a container whose exit code wasn't known (socktainer#469).
- `docker stats` kept streaming after the client disconnected (socktainer#562), and `docker logs` leaked a file handle on every call (socktainer#557).
- A malformed `filters` parameter (such as `{"label":[1]}`) was ignored, which could turn a prune into an unfiltered one that removed every stopped container; it now gets HTTP 400 (socktainer#563). A network label filter with an empty key or value no longer crashes the daemon (socktainer#564).

## [0.8.0] - 2026-12-01

### Added
- The About window now shows when Whalebridge last checked for updates, under its Check for Updates… button, as Settings does.
- A Settings checkbox to exclude container storage from Time Machine. It covers container filesystems and unpacked image layers, which can take many GB and which Apple considers recreatable. Images and volumes stay in backups, but changes made inside a container outside its volumes won't be restored. Apple's runtime 1.7 excludes these directories itself, but only when it creates them, so an install that predates 1.7 keeps backing them up until the checkbox is turned on. The checkbox shows the directories' current setting, including one made with `tmutil`, and Whalebridge doesn't change it unless you do.

### Changed
- Whalebridge now requires Apple's container runtime 1.7.x. A Whalebridge with 1.6.x installed reports it as too old and offers to download and install Apple's signed 1.7 installer, as it does for any outdated runtime. Once 1.7 is installed, Whalebridge restarts Apple's container services, which stops any running containers; start them again afterwards. Existing containers, images and volumes are kept. The bundled socktainer daemon is built against 1.7.1 (patched locally until socktainer#516 is released), and must be. 1.7's builder image runs BuildKit v0.34.1 (up from v0.29.0), and it rejects connections from Apple's builder code before 1.7 (apple/container#2428). A socktainer built for 1.6 failed every `docker build` once `container build` had started that builder. The rebuild also fixes a `COPY` of more than one file failing with "not found" when a later `RUN` step has a tmpfs mount (apple/container#2405).
- After a runtime upgrade, Whalebridge now moves the default Linux kernel to the one the new runtime recommends (for 1.7, kata 4.3.1's 6.18.56 kernel, up from 6.18.35). Upgrading the runtime alone doesn't, so upgraded installs kept starting new containers on the kernel the old runtime recommended. It downloads in the background once Whalebridge is running (about 680 MB), and the menu shows it until it finishes; containers started before then use the old kernel. Existing containers keep the kernel they were created with. Only a kernel an earlier runtime recommended is replaced, so a custom kernel stays, and the check runs once per runtime version.
- Updated the bundled socktainer daemon to v1.6.1. It includes the `docker build -q` and healthcheck probe fixes 0.7.0 patched in locally, so those patches are dropped, as is our local 409 for a container name that's already taken, now handled upstream (socktainer#478). One behavior change to be aware of: socktainer no longer rewrites other containers' hostnames in environment variable values, as Docker doesn't; a container that relied on it can opt back in with the `socktainer.rewrite-peer-hostnames=true` label (socktainer#506).

### Fixed
- `docker compose up` failed with "Invalid JSON request body" for a service with an anonymous volume (`volumes: [/data]`) (socktainer#477).
- `docker inspect` reported exit code 0 for every stopped container, so a client polling it saw every failure as success (socktainer#494).
- A container that was created but never started was reported as `exited` instead of `created`, so `docker ps --filter status=created` never matched it, which broke Compose services with a `pre_start` hook (socktainer#507).
- The `label` filter on image lists was ignored, so a client that removes the images it lists by label removed all of them (socktainer#492).
- Bind mounts of a host Unix socket (any source ending in `.sock` or `.socket`) were silently dropped; they are now passed through to the container (socktainer#496).
- Compose couldn't recreate a service that sets `hostname:`. A taken hostname or alias is also no longer reported as a conflict over the container name (socktainer#509).
- `docker cp` into a path under a volume or bind mount silently lost the files, and copying out of one returned "not found" (socktainer#511). This broke act and forgejo-runner, which copy their step scripts into a volume.

## [0.7.0] - 2026-10-27

### Added
- Settings now shows when Whalebridge last checked for updates, under the update controls.

### Changed
- Whalebridge now requires Apple's container runtime 1.6.x. A Whalebridge with 1.5.x installed reports it as too old and offers to download and install Apple's signed 1.6 installer, as it does for any outdated runtime. Once 1.6 is installed, Whalebridge restarts Apple's container services, which stops any running containers; start them again afterwards. Existing containers, images and volumes are kept. The bundled socktainer daemon must match the runtime, so the two have to be upgraded together: a socktainer built for 1.5 fails `docker run --add-host` on 1.6.
- Updated the bundled socktainer daemon to v1.6.0, built against Apple's container runtime 1.6.1 (patched locally until socktainer#485 is released). The BuildKit container that `docker build` uses is now set up by Apple's own builder code. A builder created under an earlier runtime is replaced with the current builder image the next time it has to be started, instead of being kept indefinitely. The release also includes the v1.5.4 fixes: upstream fixes for `docker inspect` always reporting `HostConfig.PortBindings` as `null` instead of the bindings the container was created with; a healthcheck probe that hangs past its timeout leaving the container `starting` for as long as it hung, instead of being recorded as a failure at the deadline; and containers owned by Apple Container plugins (`container k8s` cluster nodes, `container machine` VMs) showing up in `docker ps` and being removed by `docker container prune`. The `docker stats` and `GET /events` fixes that 0.6.0 and 0.6.1 patched in locally are now upstream, so those local patches are dropped.

### Fixed
- `docker compose up` without `-d` started every service as soon as it attached to it, in no particular order, so `depends_on` had no effect. Attached services also missed the setup the Docker API's start request does: other services couldn't reach them by service name, and their healthchecks never ran, so a `condition: service_healthy` dependency failed with "has no healthcheck configured". socktainer started a stopped container when a client attached to it, where Docker waits for the start request. Compose attaches to every service first and then starts each one in dependency order, but skipped those start requests because the services were already running. Fixed in socktainer v1.5.4 (socktainer#472, socktainer#474). `docker run`, `docker start -a` and `docker compose up -d` work as before.
- `docker build -q` hung on any build with a `RUN` step, printing nothing until interrupted. socktainer passed `-q` through to Apple's builder code, whose quiet mode stalls the build at its first output (apple/container#2387). The builder now always runs normally, and `-q` instead applies to what the build sends back, as with Docker: a quiet build prints only the image ID, so `id=$(docker build -q .)` works. Before, the builds that did finish under `-q` printed all of their progress lines too. Patched locally until socktainer#486 is released.
- A healthcheck probe that hung past its timeout kept running after the timeout, and every later probe of that container failed at once until the hung one exited, so a container could be reported `unhealthy` because of a single stuck probe. socktainer's kill of the timed-out probe failed silently because Apple's container client library before 1.6.1 sent the signal in a form the runtime didn't accept (apple/container#1941). socktainer is now built against 1.6.1, so the kill stops the probe and later probes run normally. Patched locally until socktainer#485 is released.

## [0.6.1] - 2026-10-16

### Changed
- A Whalebridge built from a git checkout (`make bundle`) now updates to the next release after the commit it was built from. Such builds still show the commit's short sha as their version, but tell Sparkle their place relative to releases: three commits past v0.6.0 ranks between 0.6.0 and 0.6.1, so it's offered 0.6.1 and later, never 0.6.0 or anything earlier. Before, Sparkle compared the sha itself, so whether a build was offered updates depended on its first character: a sha starting with a letter was offered any release, even ones older than the build, and one starting with a digit was effectively never offered one.

### Fixed
- `docker stats` given a short container ID prefix that matches more than one container now reports the ambiguous reference (HTTP 400), as other container commands do, instead of failing with a server error (socktainer#463).

## [0.6.0] - 2026-10-16

### Removed
- Power saving. Its idle stop ran `container system stop`, which shut down every running container whenever the Docker API had been quiet for the timeout, and nothing started them again on wake. Restricting it to times when no containers are running would leave nothing worth saving: idle, with no containers, socktainer and Apple's container services together use about 0.2% of one CPU core, have no idle wakeups, and show an energy impact of 0.0–0.1. socktainer now listens on `~/.socktainer/container.sock` directly again instead of behind a proxy, and the setting, the idle timeout and the menu bar's sleeping state are gone. Installs that had power saving on need no action; Whalebridge clears the old settings and the proxy's leftover socket on launch. The local socket-path patch to socktainer, which only power saving used, is dropped too.

### Fixed
- `docker stats` with no container arguments hung until some container started or stopped, and when it did run, every container's NAME showed as `--`. `docker stats <id>` also failed with "No such container" when given a container ID rather than its name. These are two socktainer bugs, now patched locally until the upstream fixes are released: `GET /events` held back its response headers until the first event (socktainer#462), and container stats only resolved names and left the name out of the response (socktainer#463).

## [0.5.2] - 2026-10-15

### Fixed
- With power saving enabled, `docker exec` printed nothing, though the command still ran and its exit code was correct (#26). When an exec has no stdin to send, the Docker CLI half-closes its side of the connection right after the upgrade and keeps reading, and the power-saving proxy treated that as the whole connection closing, dropping the exec's output before socktainer wrote it. The proxy now passes a half-close through to the other side and keeps relaying the other direction, as a direct connection to socktainer would; a client that actually disconnects still closes the connection immediately.
- With power saving enabled, output relayed through the proxy could be cut short when socktainer finished and closed its end of the connection: the proxy dropped whatever it hadn't yet passed on to the Docker client, so the tail end of a large response could go missing. The proxy now delivers everything before closing.

## [0.5.1] - 2026-10-12

### Changed
- Updated the bundled socktainer daemon to v1.5.3 (Apple's container runtime requirement is unchanged at 1.5.x). It brings upstream fixes for `docker exec` without attached stdin from clients that request a connection upgrade; `docker cp` out of a running container not finding files the container had only just written (which left e.g. `act` step outputs empty); DNS on multi-homed containers answering with an address from the wrong network; health checks running as root instead of the container's user (which broke DDEV's router when starting a second project); and input piped to an attached container being silently dropped beyond 1 MiB.
- When Apple's container runtime is missing or too old at launch, Whalebridge now checks for a Whalebridge update before offering to install the runtime. If an update is available it's offered first, since a newer Whalebridge may need a newer runtime than the one the current version would install; the runtime offer follows only if there's no update or you decline it. With automatic update checks turned off, the runtime offer appears straight away as before.

## [0.5.0] - 2026-10-09

### Changed
- Updated the bundled socktainer daemon to v1.5.2, which pins Apple's container runtime to 1.5.0 (up from 1.2.0) — Whalebridge offers to install it on systems running an older version, as with prior runtime bumps. apple/container 1.2.0 breaks outbound networking from containers on macOS 27. Three of our local patches were dropped because socktainer now handles the same cases upstream: `--privileged` granting all capabilities (socktainer#364), `docker cp` and archive reads against a never-started container (socktainer#372, #379, #395 — served from the image snapshot and staged until start, replacing our experimental bootstrap-on-demand), and the missing-runtime-state error messages that went with it. The concurrent-create 409 mapping and the Settings-driven default memory limit remain as local patches; the latter now layers onto socktainer's new support for Apple Container's `[container]` defaults, taking precedence over them when set. The socktainer releases since our last pin also bring a long list of upstream fixes, among them: `docker ps` filters (map-form filters are decoded, and `name` filters match as regexes); files copied into a not-yet-started container being applied before an attached start; volumes declared by an image's `VOLUME` instruction, whose anonymous volumes are now cleaned up with the container; image IDs accepted by `docker inspect`/`history`/`tag`/`rmi`/`create`; builds reporting their image ID and untagged builds showing up as dangling images; `docker rename` for never-started containers; image `HEALTHCHECK`s inherited on create; `--add-host` entries written to `/etc/hosts`; `-P`/`--publish-all` publishing exposed ports; DNS on named networks forwarded to the vmnet gateway resolver; and `docker events` reporting containers and images changed outside the Docker API (e.g. with the `container` CLI). One behavior change to be aware of: socktainer no longer rewrites `127.0.0.1:PORT` to the network gateway in environment variables of containers on named networks, since that broke client-facing URLs — containers that relied on it can opt back in with the `socktainer.rewrite-loopback=true` label.

### Fixed
- On a fresh install of Apple's container runtime, every `docker run`/`docker create` failed with "default kernel not configured". `container system start` asks before installing a missing default kernel, and when launched by Whalebridge — with no terminal to answer — that prompt read as "no". Whalebridge now starts the services with kernel install enabled, and installs the recommended kernel itself if the services are already running without one.
- When Whalebridge downloads Apple's container runtime installer, the Installer window now comes to the front instead of opening behind other windows, where the install looked like it had silently done nothing.

## [0.3.1] - 2026-09-14

### Added
- Sparkle's "new version available" dialog now shows that release's changelog section as its release notes, instead of an empty notes pane.
- Whalebridge now relaunches its daemon automatically when it exits unexpectedly, instead of parking on "failed" until someone noticed the menu bar and restarted by hand. Retries back off (1s, 2s, 4s, 8s, 16s) and stop after five attempts so a daemon that dies on every launch settles into "failed" rather than spinning; a daemon that ran a healthy minute before dying gets a fresh retry budget. Under power saving, an incoming Docker request skips the remaining backoff and retries immediately. Apple's container services are covered too: if they stop underneath a running daemon, Whalebridge restarts them.

### Fixed
- Fixed a crash that could kill the daemon whenever two Docker API requests arrived at the same moment on a sleeping (power-saving) Whalebridge. Both connections independently decided the daemon needed waking, and because the startup path suspends at `await` — releasing the main actor between the "is it already starting?" check and the point where that decision is recorded — both went on to launch a socktainer. The two raced to bind the same Unix socket, and the loser died with `bind(...): File exists (errno: 17)`, taking the pidfile with it and orphaning the winner, which then kept the socket held while the app reported the daemon dead. Startup is now funnelled through a single task that concurrent callers await, and every teardown path waits for the old daemon to actually exit (escalating to SIGKILL) before a new one spawns, rather than assuming SIGTERM took effect immediately.

## [0.3.0] - 2026-08-19

### Added
- Power saving: Whalebridge can now stop both its own daemon and Apple's container services after a period of inactivity, transparently restarting them on the next Docker API request instead of requiring a manual restart. Enabled by default for new installs; existing installs can opt in from Settings, where the idle timeout (default 30 minutes) is also configurable. The menu bar icon gets a moon badge while sleeping.

### Changed
- When installing or upgrading Apple's container runtime, Whalebridge now fetches the latest available patch release for the required major.minor (e.g. 1.2.2) instead of always installing the exact version baked in at build time (e.g. 1.2.0). Falls back to the baked-in version if the lookup fails for any reason (offline, rate-limited).

## [0.2.0] - 2026-08-06

### Changed
- Updated the bundled socktainer daemon to v1.2.1, which pins Apple's container runtime to 1.2.0 (up from 1.1.0) — Whalebridge now offers to install 1.2.0 on systems running an older version, the same way it has for every prior runtime bump. Two of our local patches were dropped because socktainer absorbed the same fixes upstream: the wedged-runtime startup timeout (from our own contribution, socktainer#327) and `docker logs --tail` (socktainer's own independent implementation). The remaining patches (platform branding, default memory limit, corrupted-runtime-state error messages, buildx bootstrap-on-demand + Privileged support, and the concurrent-create 409 mapping) were manually re-merged against upstream's own changes to the same files and re-verified.

## [0.1.7] - 2026-07-24

### Fixed
- `docker buildx build` could fail outright with a raw `internalError`/`exists` message when multiple builds ran concurrently against the same builder (e.g. a multi-image build script) — Apple Container correctly rejects the loser of the race to create the shared `buildx_buildkit_*` container, but that rejection surfaced as a generic HTTP 500 instead of Docker's real "name already in use" 409 Conflict, which buildx relies on to recognize the race as benign and reuse the winner's container. Verified end to end: concurrent `docker buildx build` runs against a fresh builder now both complete successfully.

## [0.1.6] - 2026-07-24

### Changed
- The menu bar icon now reflects Apple's container services, not just the Whalebridge daemon: it's dimmed whenever docker commands wouldn't work (including a running daemon over stopped container services) and animates while Whalebridge starts or restarts those services, as well as during its own startup.
- Builds made from a bare git commit now identify as that commit's short sha (About dialog, Docker API platform version) instead of masquerading as a release version.
- The socktainer component version in `docker version` now reports the vendored release (or pinned short sha) with a `-wbN` suffix for Whalebridge's local patch revision — e.g. `v1.1.1-wb7` — instead of `0.0.0-dev`.

### Added
- `docker logs --tail N` is now honored (previously the full log was always returned). Line-count-based, so it works despite Apple Container not recording per-line write times — which also remains why `--since`/`--until` can't be supported and `-t` stamps read time rather than emission time.

### Fixed
- A wedged Apple Container runtime (apple/container#1884: container/network operations hang indefinitely while reads keep working) could stop Whalebridge's daemon from starting at all — startup housekeeping (DNS-sidecar adoption, orphaned-network reaping) blocked forever on hung XPC calls and the Docker API socket was never created. That housekeeping is now time-boxed to 30 seconds; on timeout the daemon logs a warning, skips it, and comes up anyway.

## [0.1.5] - 2026-07-22

### Fixed
- `docker buildx build` now works end to end. Two bugs were blocking it: Apple Container only materializes a container's filesystem at start, not at create, so buildx seeding files into its BuildKit builder container before starting it (its docker-container driver's normal bootstrap sequence) failed outright — Whalebridge now bootstraps such a container on demand (booting its VM without yet launching its command) so the seed succeeds, and the `/start` that follows reuses that same bootstrap rather than erroring on a redundant one. Separately, `HostConfig.Privileged` was silently dropped entirely; it's now treated as granting all capabilities (the closest available equivalent), which BuildKit's build container needs to mount build contexts. Verified against two real Dockerfiles (apt-get + multi-stage COPY, and Leiningen/Maven) built and run successfully.
- The 0.1.4 "container's runtime state is missing or corrupted" message was wrong for a container that simply hasn't been started yet — that case (like buildx's, above) now either succeeds automatically or, if the automatic recovery itself fails, correctly says to run `docker start` rather than `docker rm -f`. A container that genuinely started and then lost its state (e.g. an OOM kill) still gets the crash/`docker rm -f` guidance.

## [0.1.4] - 2026-07-22

### Changed
- Containers that don't request a memory limit of their own now default to 75% of host RAM instead of Apple Container's fixed 1 GiB — a limit tight enough that ordinary workloads (e.g. a Node/vite build) can OOM well under it. Configurable in Settings (10-90%, applies the next time Whalebridge starts).
- Errors against a container whose runtime state is missing or corrupted (most often from an abnormal exit, like an OOM kill) now say so and suggest `docker rm -f`, instead of leaking a raw Cocoa/POSIX error like "stdio.log doesn't exist" or "Rootfs not found" — covers `docker logs`, `docker cp`/archive operations, and `docker export`.

## [0.1.3] - 2026-07-21

### Added
- "About Whalebridge" menu item: a dialog with the app icon, current version, GitHub and Check for Updates buttons, and acknowledgment links to socktainer and Apple's container runtime.

### Fixed
- The apiserver-restart fix from 0.1.2 only engaged when Whalebridge itself observed a runtime upgrade within a single run. It now persists the last verified apple/container version across launches, so a runtime that was upgraded before Whalebridge last started (by our own installer flow in an earlier run, or manually) still gets its apiserver restarted instead of trusting a stale already-running process.

## [0.1.2] - 2026-07-21

### Fixed
- Apple's container installer updates files on disk but doesn't restart an already-running apiserver, which can keep serving the pre-upgrade version until something restarts it. socktainer's own compatibility check pings that live process and would fail with a version-mismatch error even after Whalebridge detected the upgrade was installed. Whalebridge now restarts Apple's container services after a runtime install instead of just starting them if they weren't already running.

## [0.1.1] - 2026-07-20

### Changed
- Updated the bundled socktainer daemon to v1.1.1. Upstream absorbed our pull-progress patch as a native feature, so it was dropped rather than reapplied; the platform-branding patch remains.
- Renamed "Daemon" to "Whalebridge" throughout the menu bar UI (status line, start/stop buttons, log menu item, failure messages).

## [0.1.0] - 2026-07-17

Initial release.

### Added
- Bundles and supervises a patched [socktainer](https://github.com/socktainer/socktainer) daemon, exposing the Docker Engine API over Apple's native [container](https://github.com/apple/container) runtime.
- Menu bar UI: daemon and Apple container runtime status, a Containers section listing running containers with a "Stopped" submenu, Docker context management, and a daemon log shortcut.
- Sparkle auto-update with a "Check for Updates" menu item.
- Launch at login, on by default, configurable from a new Settings window.
- Animated menu bar icon while the daemon is starting.
- CI on every push and pull request: app unit tests, socktainer's own test suite run against our patches, and a live integration job driving the real Docker API.
- Tag-triggered release pipeline: build, sign, generate a Sparkle appcast, and publish a GitHub Release.

[Unreleased]: https://github.com/cap10morgan/whalebridge/compare/v0.8.0...HEAD
[0.8.0]: https://github.com/cap10morgan/whalebridge/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/cap10morgan/whalebridge/compare/v0.6.1...v0.7.0
[0.6.1]: https://github.com/cap10morgan/whalebridge/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/cap10morgan/whalebridge/compare/v0.5.2...v0.6.0
[0.5.2]: https://github.com/cap10morgan/whalebridge/compare/v0.5.1...v0.5.2
[0.5.1]: https://github.com/cap10morgan/whalebridge/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/cap10morgan/whalebridge/compare/v0.3.1...v0.5.0
[0.3.1]: https://github.com/cap10morgan/whalebridge/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/cap10morgan/whalebridge/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/cap10morgan/whalebridge/compare/v0.1.7...v0.2.0
[0.1.7]: https://github.com/cap10morgan/whalebridge/compare/v0.1.6...v0.1.7
[0.1.6]: https://github.com/cap10morgan/whalebridge/compare/v0.1.5...v0.1.6
[0.1.5]: https://github.com/cap10morgan/whalebridge/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/cap10morgan/whalebridge/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/cap10morgan/whalebridge/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/cap10morgan/whalebridge/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/cap10morgan/whalebridge/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/cap10morgan/whalebridge/releases/tag/v0.1.0
