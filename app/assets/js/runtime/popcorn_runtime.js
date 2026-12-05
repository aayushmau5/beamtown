const BOOT_TIMEOUT_MS = 15000

export class PopcornRuntime {
  constructor({ iframe, sandboxUrl }) {
    this.iframe = iframe
    this.origin = new URL(sandboxUrl).origin
    this.src = `${sandboxUrl}/sandbox.html`
    this.handler = () => {}
    this.ready = false
    this.listener = (event) => this.receive(event)
    window.addEventListener("message", this.listener)
  }

  onMessage(handler) {
    this.handler = handler
  }

  start() {
    this.ready = false
    clearTimeout(this.timer)
    this.timer = setTimeout(() => {
      if (!this.ready) this.handler({ type: "boot_failed", message: "the sandbox didn't start in 15 seconds" })
    }, BOOT_TIMEOUT_MS)
    this.iframe.src = this.src
  }

  run(key, source) {
    if (!this.ready) return
    this.post({ type: "run", key, source })
  }

  stop() {
    if (this.ready) this.post({ type: "stop" })
  }

  send(message) {
    if (this.ready) this.post(message)
  }

  destroy() {
    clearTimeout(this.timer)
    window.removeEventListener("message", this.listener)
  }

  post(message) {
    this.iframe.contentWindow?.postMessage(message, this.origin)
  }

  receive(event) {
    if (event.origin !== this.origin || event.source !== this.iframe.contentWindow) return
    const message = event.data || {}
    if (message.type === "ready" || message.type === "vm_restarted") {
      this.ready = true
      clearTimeout(this.timer)
    }
    if (message.type === "boot_failed") {
      this.ready = false
      clearTimeout(this.timer)
    }
    this.handler(message)
  }
}
