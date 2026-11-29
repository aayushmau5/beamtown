const RUNTIME_TEXT = {
  booting: "runtime booting",
  ready: (s) => `runtime ready in ${s.bootMs}ms`,
  running: "running",
  unavailable: "runtime unavailable",
}

export class StatusLine {
  constructor(root, { onToggleVim }) {
    this.root = root
    this.state = { mode: "normal", key: "", dirty: false, runtime: "booting", bootMs: 0, processes: 0, line: 1, column: 1, vim: true }
    this.root.addEventListener("click", (event) => {
      if (event.target.closest("[data-toggle-vim]")) onToggleVim(!this.state.vim)
    })
    this.render()
  }

  set(partial) {
    this.state = { ...this.state, ...partial }
    this.render()
  }

  render() {
    const s = this.state
    const runtime = typeof RUNTIME_TEXT[s.runtime] === "function" ? RUNTIME_TEXT[s.runtime](s) : RUNTIME_TEXT[s.runtime]
    const modeName = s.mode ? s.mode.replace("linewise", "line").replace("blockwise", "block") : ""
    const mode = s.vim && s.mode ? `-- ${modeName.toUpperCase()} --` : "standard keys"
    const processes = s.processes === 1 ? "1 process" : `${s.processes} processes`

    this.root.replaceChildren(
      this.span(mode, "text-ink font-medium"),
      this.span(s.key),
      this.span(s.dirty ? "unsaved" : "saved", s.dirty ? "text-vermilion" : ""),
      this.span(runtime, "ml-auto"),
      this.span(processes),
      this.span(`${s.line}:${s.column}`),
      this.toggle(s.vim),
    )
  }

  span(text, className = "") {
    const node = document.createElement("span")
    node.className = className
    node.textContent = text
    return node
  }

  toggle(on) {
    const button = document.createElement("button")
    button.dataset.toggleVim = ""
    button.className = "underline underline-offset-2 hover:text-ink"
    button.textContent = on ? "vim on" : "vim off"
    return button
  }
}
