export class FakeRuntime {
  constructor() {
    this.handler = () => {}
    this.timers = []
  }

  onMessage(handler) {
    this.handler = handler
  }

  start() {
    this.later(120, () => this.emit({ type: "ready", bootMs: 120 }))
  }

  run(_key, source) {
    this.clear()
    const lines = source.split("\n")
    const failAt = lines.findIndex((l) => l.includes("#!compile_error"))
    if (failAt >= 0) {
      this.emit({ type: "compile_error", diagnostics: [{ line: failAt + 1, column: 1, severity: "error", message: "undefined function nope/0 (fake)" }] })
      return this.emit({ type: "status", status: "idle", processes: 0 })
    }

    this.emit({ type: "status", status: "running", processes: 0 })
    let delay = 10
    for (const line of lines) {
      const match = /IO\.puts\(?\s*"([^"]*)"/.exec(line)
      if (match) this.later((delay += 25), () => this.emit({ type: "stdout", text: match[1] + "\n" }))
    }

    if (source.includes("#!raise")) {
      return this.later(delay + 25, () => {
        this.emit({ type: "exception", message: "** (RuntimeError) boom (fake)", stacktrace: "    val.ex:3: (file)" })
        this.emit({ type: "status", status: "idle", processes: 0 })
      })
    }

    this.later(delay + 25, () => {
      this.emit({ type: "result", value: ":ok" })
      const long = source.includes("#!long")
      this.emit({ type: "status", status: long ? "running" : "idle", processes: long ? 2 : 0 })
      if (long) this.later(1500, () => this.emit({ type: "log", level: "error", message: "GenServer #PID<0.140.0> terminating (fake)" }))
    })
  }

  stop() {
    this.clear()
    this.emit({ type: "status", status: "idle", processes: 0 })
  }

  destroy() {
    this.clear()
  }

  emit(message) {
    this.handler(message)
  }

  later(ms, fn) {
    this.timers.push(setTimeout(fn, ms))
  }

  clear() {
    this.timers.forEach(clearTimeout)
    this.timers = []
  }
}
