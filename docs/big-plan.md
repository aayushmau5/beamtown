# Beamtown: the big plan

Beamtown is Val Town for Elixir. You write small Elixir or Erlang programs, called
**vals**, in the browser. Each val runs on a BEAM virtual machine inside your own
browser tab, using [Popcorn](https://github.com/software-mansion/popcorn) (the
Erlang/OTP VM compiled to WebAssembly). Vals are public and social: other people
can import them, fork them, like them, and comment on them.

This document is the high-level map. 

## What we want

1. **Run Elixir in the browser.** Write a val, press run, and it executes in a
   BEAM VM in your tab. No server runs your code.
2. **Social code.** Import other people's vals as dependencies. Fork, like, and
   comment on vals.
3. **Nodes that talk.** BEAM VMs in different browsers, anywhere in the world,
   can send each other messages.
4. **Safer imports.** Analyze val code so people can see what an import is able
   to do before they use it.
5. **atproto-native.** Vals, comments, likes, and forks are atproto records that
   users own, stored on their PDS.

## Core concepts

- **Val**: a single file of Elixir or Erlang source owned by a user, addressed
  as `@handle/val_name`. It has versions. Its source is the canonical artifact.
- **Runtime**: a Popcorn VM running in a sandboxed iframe on a separate origin.
  It compiles val source in the browser and loads the resulting modules.
- **Import**: one val depending on another at a pinned version.
- **Node**: a running Beamtown runtime with its own public key, reachable by
  other nodes through a relay.
- **Capabilities**: labels on a val that say what it can touch, such as the page
  (`Popcorn.JS`), the network (`Popcorn.Fetch`), or other nodes.

## Decisions

### A val is one script-shaped file

A val is a single file, shaped like an `.exs` script, not a Mix project. A Mix
project is too much ceremony for a few lines of code, and Mix is not in the
Popcorn bundle.

- **Modules** in the file are what the val exports. Other vals import them.
- **Top-level code** is the script body. It runs when you press run.

```elixir
use_val "@alice/slugify", version: 3

defmodule Greeter do
  def hello(name), do: "hi #{Slugify.slug(name)}"
end

Greeter.hello("Ada Lovelace")
```

Beamtown compiles each module under a hidden, val-specific name, such as
`Beamtown.Vals.Aayush.Greeter.Greeter`. `use_val` sets up aliases, so authors and
importers write the short name (`Greeter`, `Slugify`). Two vals can define the
same module name without clashing.

Later, not now: multi-file vals ("projects"), and a `Mix.install`-style line for
pure-Elixir Hex packages, precompiled on the server.

### Vals can run once or keep running

A val can be a run-once script, or it can start long-running processes, such as
a GenServer that other vals or other nodes message.

### Where vals run

The server's own BEAM cannot run untrusted code safely, because one VM has no
sandbox between modules. Val Town learned the same lesson in JavaScript: three
in-language sandboxes (Node `vm`, `vm2`, Deno Workers) were escaped before they
moved to one OS process per run.

Vals run in this order of priority:

1. **In the browser.** Run-once and long-running vals work today, at no cost to
   us. Long-running vals stop when the tab closes.
2. **Bring your own node.** A small `beamtown` CLI runs your vals on a native
   BEAM on your own machine or server, connected through the relay. You pay for
   it and you own the risk. Built with node messaging (sub-project 4).
3. **Beamtown-hosted.** One microVM or container per user running native BEAM.
   Not planned until people ask for it. It makes us responsible for compute
   costs and abuse.

Rejected: running Popcorn's `beam.wasm` on the server through
[erlang_wasm](https://github.com/benoitc/erlang_wasm). It is a pure-Erlang WASM
interpreter, so this would be BEAM inside WASM inside BEAM, and it does not
support the Emscripten and pthread setup that `beam.wasm` expects. A native BEAM
in a container is faster and a stronger sandbox.

### Imports run with the importer's access

An imported val runs in the importer's VM and can reach anything the importer's
val can reach. Val Town hit this in 2023: imported code could read the caller's
secrets, until they split imports into separate processes. Secrets and
capability labels (sub-project 5) must be designed with this in mind from
sub-project 1, not added later.

## High-level architecture

```
Browser (beamtown origin)                Browser (sandbox origin)
+-----------------------------+          +---------------------------+
| Editor, feeds, profiles     |  embeds  | Popcorn VM                |
| atproto OAuth session       | -------> |  compiles + runs vals     |
+-----------------------------+          |  talks to relay           |
            |                            +---------------------------+
            |                                         |
            v                                         v
+-----------------------------+          +---------------------------+
| Beamtown server (Phoenix)   |          | Relay (Phoenix WebSocket, |
|  AppView: indexes records   |          |  iroh later)              |
|  val resolver + .beam cache |          +---------------------------+
|  optional Beamtown PDS      |
+-----------------------------+
            ^
            | firehose
+-----------------------------+
| atproto network: user PDSes |
+-----------------------------+
```

The page and the runtime live on different origins. A val can never read the
user's Beamtown session or atproto tokens.

## Sub-projects

Built in this order. Each one ends in something usable.

### 1. Run vals in the browser

An editor and a sandboxed Popcorn runtime. Type a val, run it, see output.

- Runtime iframe on a separate origin, with the headers Popcorn needs.
- In-browser compile of val source, with modules renamed to hidden per-val
  names so two vals can define the same module name.
- Top-level script body runs on "run". Processes a val starts keep running
  until the tab closes or the user stops them.
- Output, errors, and logs streamed back to the editor.
- Storage is local or a simple server table for now.

**Done when:** you can write, save, and run a val, and a broken val shows a
readable error without crashing the runtime.

### 2. Imports between vals

- Reference another val with `use_val "@handle/val_name", version: n`, which
  also sets up aliases for its modules.
- Resolve the dependency graph, fetch sources, compile in order, load into the
  runtime.
- Optional server-side cache of compiled `.beam` files, keyed by source hash and
  OTP version.
- Intellisense for imported vals, extending the intellisense design:
  - The VM caches dependency sources by val key and version, so editor requests
    don't resend them on every keystroke.
  - `check` compiles each import's pinned source under the check prefix before
    the importing val, so calls to missing functions in an import are
    underlined.
  - `symbols` records which val each module and function came from, such as
    `@alice/slugify v3`, so hover can say where a function lives.
  - Imports that haven't been loaded yet complete from their parsed source.
- Intellisense for Mix-installed libraries, once `Mix.install` runs in the VM
  (this needs Popcorn main, not 1.0.2):
  - Function completion and `check` already work once the library is loaded,
    because both ask the VM.
  - The module-name list is cached in `persistent_term` forever, so `Jas` never
    completes to `Jason`. Clear the cache after an install.
  - Docs, hover and signature help read only the editor's stdlib index, so they
    show nothing for a library. Add a `docs` intellisense kind: when the index
    has no entry for a module, the editor asks the VM, which answers with
    `Code.fetch_docs/1`. Libraries compiled in the VM keep their `Docs` chunk.
  - The stdlib index stays the trusted source. VM docs are used only for
    libraries the val chose itself, so a val can only fake its own deps' docs.
  - `check` must never run `Mix.install`, because compiling deps takes far
    longer than its 2 s timeout.
  - Installs vanish when the page reloads, so intellisense for a library only
    works after the val has run in this VM.

**Done when:** a val can import another user's val, and editing the original
does not break vals pinned to an older version.

### 3. atproto storage and social

- A Lexicon (a schema for record types) for vals, val versions, comments, likes,
  and forks.
- Log in with any atproto account through OAuth. Beamtown writes records to the
  user's own PDS.
- An optional Beamtown-hosted PDS for people without an account.
- An AppView (our indexer reading the network firehose) that builds feeds,
  profiles, search, and the import index.

**Done when:** a val created on Beamtown lives in the author's PDS, and a like or
comment from another user shows up on it.

### 4. Node-to-node messaging

- Each runtime gets an Ed25519 key pair and is addressed by its public key.
- A relay server forwards messages between nodes. Start with a Phoenix WebSocket
  relay. Consider iroh later for native nodes and direct links.
- Message passing between named mailboxes, not Erlang distribution. Distribution
  would let any connected node run arbitrary code in yours.
- A `beamtown` CLI that runs vals on a native BEAM you host yourself, as an
  always-on node.

**Done when:** two vals in two browsers, on different networks, exchange
messages by public key, and a val on a self-hosted node keeps running with no
browser open.

### 5. Code analysis

- Read each val's compiled BEAM bytecode and list the remote calls it makes.
- Turn those calls into capability labels shown on the val and on every import.
- Flag changes in capabilities between versions of an imported val.

**Done when:** importing a val shows what it can access, and an update that adds
network access is flagged.

## What we already know

A throwaway spike on 2026-11-28 (Popcorn 1.0.2, Elixir 1.20.1, OTP 29,
Chromium) showed:

- `Code.compile_string` works in the browser: about 85 ms the first time and
  8 ms warm. The bundle must include `:compiler`, and tree-shaking must be off.
- Fetching a server-compiled `.beam` and calling `:code.load_binary` works.
- Hot code loading behaves like native BEAM.
- The first load is about 3.8 MB brotli. The VM boots in 140 to 350 ms.
- Popcorn needs COOP/COEP headers. An opaque-origin sandbox (`sandbox` without
  `allow-same-origin`) fails to load under a COEP parent. A separate origin with
  `sandbox="allow-scripts allow-same-origin"` and
  `allow="cross-origin-isolated"` works.
- Module names are global per VM, so vals need namespacing.

## Open questions

- Safari and Firefox support for the sandbox setup (only Chromium was tested).
- How to rename modules at compile time: AST rewrite before compiling, or
  rewriting the compiled BEAM.
- How secrets reach a val, and how to keep them from imported vals.
- Whether vals need triggers like Val Town's HTTP, cron, and email vals, and
  whether those run only on self-hosted nodes.
- Size limits for val source in atproto records, and when to store it as a blob.
- Moderation and abuse handling for public vals.

## Non-goals for now

- Running user code on Beamtown servers, until people ask for hosted vals.
- Multi-file vals and Hex packages.
- Erlang distribution between untrusted nodes.
- Native NIFs, OS processes, or raw TCP/UDP inside vals (Popcorn does not
  support them).
