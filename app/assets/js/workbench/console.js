const el = (tag, className, text) => {
  const node = document.createElement(tag)
  if (className) node.className = className
  if (text !== undefined) node.textContent = text
  return node
}

export class Console {
  constructor(root, { onJump }) {
    this.root = root
    this.onJump = onJump
    this.block = null
    this.scrollPending = false
    root.addEventListener("keydown", (event) => this.onKey(event))
    root.addEventListener("click", (event) => {
      const entry = event.target.closest("[data-line]")
      if (entry) this.jump(entry)
      const action = event.target.closest("[data-note-action]")
      if (action) this.actions.get(action.dataset.noteAction)?.()
    })
    this.actions = new Map()
  }

  clear() {
    this.root.replaceChildren()
    this.block = null
    this.actions.clear()
  }

  beginRun(key) {
    this.block = el("section", "bt-run")
    const header = el("div", "bt-run-header")
    header.append(el("span", "", key), el("span", "", new Date().toLocaleTimeString()))
    this.block.append(header)
    this.root.append(this.block)
    this.scroll()
  }

  stdout(text) {
    const last = this.current().lastElementChild
    if (last?.classList.contains("bt-stdout")) last.append(text)
    else this.add(el("pre", "bt-stdout bt-entry", text))
  }

  result(value, ms) {
    const row = el("div", "bt-result bt-entry")
    row.append(el("span", "bt-arrow", "→ "), el("span", "bt-value", value), el("span", "bt-ms", ` ${ms}ms`))
    this.add(row)
  }

  compileErrors(list) {
    for (const { line, column, message } of list) {
      const row = el("div", "bt-error bt-entry")
      row.tabIndex = 0
      row.dataset.line = line
      row.dataset.column = column
      row.append(el("span", "bt-where", `${line}:${column} `), el("span", "", message))
      this.add(row)
    }
  }

  exception(message, stacktrace) {
    const row = el("div", "bt-error bt-entry")
    row.tabIndex = 0
    row.append(el("pre", "", message))
    if (stacktrace) row.append(el("pre", "bt-stack", stacktrace))
    const line = /val\.ex:(\d+)/.exec(stacktrace || "")?.[1]
    if (line) {
      row.dataset.line = line
      row.dataset.column = 1
    }
    this.add(row)
  }

  log(level, message) {
    const row = el("div", "bt-log bt-entry")
    row.tabIndex = 0
    row.append(el("span", "bt-where", `log · ${level} `), el("pre", "", message))
    this.add(row)
  }

  note(text, { action } = {}) {
    const row = el("div", "bt-note bt-entry", text)
    if (action) {
      const id = String(this.actions.size + 1)
      this.actions.set(id, action.run)
      const button = el("button", "bt-note-action", action.label)
      button.dataset.noteAction = id
      row.append(" ", button)
    }
    this.add(row)
  }

  focus() {
    const entries = this.entries()
    ;(entries[entries.length - 1] || this.root).focus()
  }

  current() {
    if (!this.block) {
      this.block = el("section", "bt-run")
      this.root.append(this.block)
    }
    return this.block
  }

  add(node) {
    if (!node.hasAttribute("tabindex")) node.tabIndex = -1
    this.current().append(node)
    this.scroll()
  }

  entries() {
    return [...this.root.querySelectorAll(".bt-entry")]
  }

  onKey(event) {
    const entries = this.entries()
    const index = entries.indexOf(document.activeElement)
    if (event.key === "j") entries[Math.min(index + 1, entries.length - 1)]?.focus()
    else if (event.key === "k") entries[Math.max(index - 1, 0)]?.focus()
    else if (event.key === "Enter" && document.activeElement?.dataset.line) this.jump(document.activeElement)
    else return
    event.preventDefault()
  }

  jump(entry) {
    this.onJump(Number(entry.dataset.line), Number(entry.dataset.column || 1))
  }

  scroll() {
    if (this.scrollPending) return
    this.scrollPending = true
    requestAnimationFrame(() => {
      this.scrollPending = false
      this.root.scrollTop = this.root.scrollHeight
    })
  }
}
