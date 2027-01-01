# Agent Handoff Protocol

A draft wire standard for coding agents to ask for help, reply to requests
and transfer responsibility for a specific Git revision. A coordinator can
be a local program or a service. Implementations can choose their own
language, storage, transport and model provider.

[Read the v1 specification](SPEC.md) · [JSON Schema](message.schema.json) ·
[Example trace](trace.jsonl) · [MIT license](LICENSE)

## Try the conformance tests on Linux

With GNU Make, Blood 0.0.30 and Clang 16 or newer with LLD on your PATH,
run the following from the repository root. No package dependencies are
needed. Set `BLOOD_CC` to the path of Clang if it is outside your PATH.

```sh
make check
build/handoff-check < trace.jsonl
```

Use `make` for the binary alone. Optionally install it and the schema with
`make install PREFIX="$HOME/.local"`. Packagers can set `DESTDIR`.

With [Sangulum Build](https://github.com/timfewi/sangulum.build) installed,
run `sangulum verify handoff-check` to build the release binary and run the
Blood tests in isolation. Use `make check` for the CLI examples as well.

With Nix and flakes enabled, the lock file pins the Linux environment
for x86-64 and AArch64. The flake also checks the schema against every
event in the example.

```sh
nix flake check
nix run . < trace.jsonl
nix develop -c make check
```

The Blood checker reads one complete, nonempty JSON Lines trace on
standard input. It reports the distinct event count on success (exit 0)
or the first invalid line on standard error (exit 1 for invalid input,
2 for I/O errors or input over 16 MiB). The input cap belongs to the test
tool. The protocol has no fixed log length. The checker only needs stdio.

## Implement an adapter

1. Map your task and worker identities to stable IDs within one queue.
   Export a request and its answer using the first two lines of
   [trace.jsonl](trace.jsonl) as a fixture. Check each event against the
   schema and pipe the export through `handoff-check`.
2. Exercise an offer and acceptance in a disposable repository. Replace
   the sample commit IDs with real full IDs. Retry each event and verify
   that your store returns the original receipt without changing state.
3. Try a second acceptance, a different recipient, a stale task revision
   and an expired lease. Check that the store refuses each operation
   without appending an event. Run the checker on the entire resulting
   queue log, including the original requests.
4. Document the version you support, your transport and how callers select
   the queue. Pin a commit of this draft when testing interoperability.

The schema checks one decoded object. The checker also enforces wire
encoding, byte budgets, participants, ordering, replies and observed
revisions. Concurrency, authorization, lease validity and Git state
require tests of your own coordinator.
