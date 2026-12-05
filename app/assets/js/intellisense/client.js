const TIMEOUT_MS = 7000
const MAX_ITEMS = 200
const MAX_TEXT = 20000
const MAX_CHARS = 1000000
const NAME = /^[A-Za-z_][A-Za-z0-9_]*[?!]?$/
const MODULE_NAME = /^[A-Za-z_][A-Za-z0-9_.]*$/
const ITEM_KINDS = new Set(["variable", "module", "function", "macro"])
const FUNCTION_KINDS = new Set(["function", "macro"])
const SEVERITIES = new Set(["error", "warning"])

const text = (value, max = MAX_TEXT) => typeof value === "string" && value.length <= max
const count = (value) => Number.isInteger(value) && value >= 0 && value < 10000000

const validItem = (item) =>
  item &&
  text(item.label, 200) &&
  ITEM_KINDS.has(item.kind) &&
  text(item.name, 200) &&
  NAME.test(item.name) &&
  (item.module === undefined || (text(item.module, 300) && MODULE_NAME.test(item.module))) &&
  Array.isArray(item.arities) &&
  item.arities.length <= 50 &&
  item.arities.every(count)

const validFunction = (fn) =>
  fn &&
  text(fn.name, 200) &&
  count(fn.arity) &&
  (fn.defaults === undefined || count(fn.defaults)) &&
  FUNCTION_KINDS.has(fn.kind) &&
  text(fn.signature, 1000) &&
  text(fn.doc) &&
  Array.isArray(fn.specs) &&
  fn.specs.length <= 20 &&
  fn.specs.every((spec) => text(spec, 2000))

const validModule = (module) =>
  module &&
  text(module.name, 300) &&
  text(module.doc) &&
  Array.isArray(module.functions) &&
  module.functions.length <= MAX_ITEMS &&
  module.functions.every(validFunction)

const validDiagnostic = (d) =>
  d && count(d.line) && count(d.column) && SEVERITIES.has(d.severity) && text(d.message)

const moduleSize = (module) =>
  module.name.length +
  module.doc.length +
  module.functions.reduce(
    (sum, fn) => sum + fn.name.length + fn.doc.length + fn.signature.length + fn.specs.reduce((n, spec) => n + spec.length, 0),
    0
  )

const withinBudget = (modules) => {
  const kept = []
  let total = 0
  for (const module of modules) {
    total += moduleSize(module)
    if (total > MAX_CHARS) break
    kept.push(module)
  }
  return kept
}

export function validate(kind, result) {
  if (kind === "complete") return Array.isArray(result) ? result.slice(0, MAX_ITEMS).filter(validItem) : null

  if (kind === "signature") {
    if (!result || result.found !== true) return null
    const ok = text(result.module, 300) && text(result.name, 200) && count(result.arity) && count(result.active_arg)
    return ok ? { module: result.module, name: result.name, arity: result.arity, activeArg: result.active_arg } : null
  }

  if (kind === "check" || kind === "symbols") {
    if (!result || !Array.isArray(result.diagnostics) || !Array.isArray(result.symbols)) return null
    return {
      diagnostics: result.diagnostics.slice(0, MAX_ITEMS).filter(validDiagnostic),
      symbols: withinBudget(result.symbols.slice(0, MAX_ITEMS).filter(validModule)),
    }
  }

  return null
}

export class IntellisenseClient {
  constructor(send) {
    this.send = send
    this.nextId = 1
    this.pending = new Map()
    this.latest = new Map()
  }

  request(kind, payload) {
    const id = this.nextId++
    this.latest.set(kind, id)
    return new Promise((resolve) => {
      const timer = setTimeout(() => this.settle(id, null), TIMEOUT_MS)
      this.pending.set(id, { kind, resolve, timer })
      try {
        this.send({ type: "intellisense", id, request: { kind, ...payload } })
      } catch {
        this.settle(id, null)
      }
    })
  }

  receive(message) {
    const entry = this.pending.get(message?.id)
    if (!entry) return
    const fresh = this.latest.get(entry.kind) === message.id
    this.settle(message.id, fresh && message.ok === true ? validate(entry.kind, message.result) : null)
  }

  settle(id, value) {
    const entry = this.pending.get(id)
    if (!entry) return
    clearTimeout(entry.timer)
    this.pending.delete(id)
    entry.resolve(value)
  }

  reset() {
    for (const id of [...this.pending.keys()]) this.settle(id, null)
  }
}
