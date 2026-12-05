import { Popcorn } from "./popcorn/index.mjs"

const parentOrigin =
  location.ancestorOrigins?.[0] || (document.referrer ? new URL(document.referrer).origin : null)

if (!parentOrigin) console.error("beamtown sandbox: unknown parent origin")

let vm = null
let restarting = false

const post = (message) => {
  if (parentOrigin) window.parent.postMessage(message, parentOrigin)
}

async function boot() {
  const started = performance.now()
  vm = await Popcorn.init({
    onEvent: (message) => post(message),
    onError: () => restart(),
  })
  return Math.round(performance.now() - started)
}

async function restart() {
  if (restarting) return
  restarting = true
  vm = null
  try {
    await boot()
    document.getElementById("preview")?.replaceChildren()
    post({ type: "vm_restarted" })
  } catch (error) {
    post({ type: "boot_failed", message: String(error) })
  } finally {
    restarting = false
  }
}

const INTELLISENSE_KINDS = new Set(["complete", "signature", "check", "symbols"])

async function answer({ id, request }) {
  if (!Number.isInteger(id)) return
  if (!vm || !request || !INTELLISENSE_KINDS.has(request.kind)) {
    post({ type: "intellisense_reply", id, ok: false })
    return
  }
  const source = String(request.source ?? "")
  const args =
    request.kind === "check" || request.kind === "symbols"
      ? [request.kind, source]
      : [request.kind, source, Number(request.line) | 0, Number(request.column) | 0]
  const timeoutMs = request.kind === "check" ? 6000 : 2000

  try {
    const result = await vm.call("intellisense", args, { timeoutMs })
    post({ type: "intellisense_reply", id, ok: true, result })
  } catch {
    post({ type: "intellisense_reply", id, ok: false })
  }
}

window.addEventListener("message", async (event) => {
  if (event.source !== window.parent || event.origin !== parentOrigin) return
  const message = event.data || {}
  if (message.type === "intellisense") return answer(message)
  if (!vm) return

  try {
    if (message.type === "run") {
      document.getElementById("preview")?.replaceChildren()
      await vm.call("runner", ["run", String(message.key), String(message.source)], { timeoutMs: 10000 })
    } else if (message.type === "stop") {
      await vm.call("runner", ["stop"], { timeoutMs: 10000 })
    }
  } catch (error) {
    post({ type: "exception", message: String(error), stacktrace: "" })
    post({ type: "status", status: "idle", processes: 0 })
    if (String(error).includes("No process registered")) restart()
  }
})

restarting = true
boot()
  .then((bootMs) => post({ type: "ready", bootMs }))
  .catch((error) => post({ type: "boot_failed", message: String(error) }))
  .finally(() => {
    restarting = false
  })
