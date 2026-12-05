import { createEditor } from "../editor/create_editor"
import { Console } from "../workbench/console"
import { StatusLine } from "../workbench/status_line"
import { makeSplit } from "../workbench/splits"
import { PopcornRuntime } from "../runtime/popcorn_runtime"
import { Docs } from "../intellisense/docs"
import { IntellisenseClient } from "../intellisense/client"
import { completion } from "../intellisense/completion"
import { intellisenseKeys } from "../intellisense/keys"
import { docsHover, showDocsAtCursor } from "../intellisense/hover"
import { signatureHelp } from "../intellisense/signature"

const VIM_KEY = "beamtown:vim"

const readVim = () => {
  try {
    return localStorage.getItem(VIM_KEY) !== "off"
  } catch {
    return true
  }
}

const writeVim = (on) => {
  try {
    localStorage.setItem(VIM_KEY, on ? "on" : "off")
  } catch {}
}

const createRuntime = (el) => {
  return new PopcornRuntime({
    iframe: el.querySelector("#sandbox"),
    sandboxUrl: el.dataset.sandboxUrl,
  })
}

export const ValEditor = {
  mounted() {
    const { source, key, readOnly } = this.el.dataset
    this.key = key
    this.readOnly = readOnly === "true"
    this.savedSource = source
    this.page = this.el.closest("[data-editor-page]")
    this.runStartedAt = 0
    this.runtimeReady = false

    const vimOn = readVim()
    this.docs = new Docs(this.el.dataset.docsUrl)
    this.intellisense = new IntellisenseClient((message) => this.runtime?.send(message))
    this.request = (kind, payload) => (this.runtimeReady ? this.intellisense.request(kind, payload) : Promise.resolve(null))
    this.editVersion = 0
    this.pinnedVersion = -1
    const extensions = [
      intellisenseKeys,
      completion({ request: this.request, docs: this.docs }),
      docsHover({ docs: this.docs }),
      signatureHelp({ request: this.request, docs: this.docs }),
    ]

    this.status = new StatusLine(document.getElementById("status-line"), {
      onToggleVim: (on) => this.setVim(on),
    })
    this.status.set({ key, vim: vimOn })

    this.console = new Console(this.el.querySelector("#console"), {
      onJump: (line, column) => this.editor.goTo(line, column),
    })

    this.editor = createEditor(this.el.querySelector("#editor"), {
      doc: source,
      readOnly: this.readOnly,
      vim: vimOn,
      extensions,
      commands: {
        run: () => this.run(),
        stop: () => this.stop(),
        save: () => this.save(),
        focusPreview: () => this.el.querySelector("#preview-pane").focus(),
        focusConsole: () => this.console.focus(),
        open: (target) => this.open(target),
        setVim: (on) => this.setVim(on),
        docs: () => showDocsAtCursor(this.editor.view, this.docs),
      },
      onChange: (doc) => {
        this.status.set({ dirty: doc !== this.savedSource })
        this.editVersion++
        this.scheduleCheck()
      },
      onCursor: ({ line, column }) => this.status.set({ line, column }),
      onModeChange: (mode) => this.status.set({ mode }),
    })

    makeSplit(this.el.querySelector("#split-x"), this.el, { axis: "x", cssVar: "--editor-width", storageKey: "beamtown:split-x", min: 30, max: 80 })
    const right = this.el.querySelector("#split-y").parentElement
    makeSplit(this.el.querySelector("#split-y"), right, { axis: "y", cssVar: "--preview-height", storageKey: "beamtown:split-y", min: 15, max: 85 })

    this.onAction = (event) => {
      const action = event.target.closest("[data-action]")?.dataset.action
      if (action === "run") this.run()
      if (action === "stop") this.stop()
      if (action === "save") this.save()
      if (action === "clear") this.console.clear()
    }
    this.page.addEventListener("click", this.onAction)

    this.onPaneKey = (event) => {
      if (event.key === "Escape" && event.target.closest("#console, #preview-pane")) this.editor.focus()
    }
    this.el.addEventListener("keydown", this.onPaneKey)

    this.runtime = createRuntime(this.el)
    this.runtime.onMessage((message) => this.onRuntime(message))
    this.status.set({ runtime: "booting" })
    this.runtime.start()

    if (this.readOnly) this.console.note("Read-only. You can run it, but not save.")
    this.editor.focus()
  },

  destroyed() {
    this.gone = true
    clearTimeout(this.checkTimer)
    this.intellisense?.reset()
    this.page?.removeEventListener("click", this.onAction)
    this.runtime?.destroy()
    this.editor?.view.destroy()
  },

  run() {
    if (!this.runtimeReady) return this.console.note("The runtime is still starting.")
    this.console.beginRun(this.key)
    this.runStartedAt = performance.now()
    this.runtime.run(this.key, this.editor.getDoc())
  },

  scheduleCheck() {
    clearTimeout(this.checkTimer)
    this.checkTimer = setTimeout(() => this.runCheck(), 600)
  },

  async runCheck() {
    if (!this.runtimeReady) return
    const version = this.editVersion
    const result = await this.request(this.readOnly ? "symbols" : "check", { source: this.editor.getDoc() })
    if (this.gone || !result || version !== this.editVersion || version === this.pinnedVersion) return
    this.docs.setValSymbols(result.symbols)
    this.editor.showDiagnostics(result.diagnostics)
  },

  stop() {
    if (!this.runtimeReady) return
    this.runtime.stop()
    this.console.note("Stopped.")
  },

  save() {
    if (this.readOnly) return this.console.note("Read-only. You can run it, but not save.")
    const source = this.editor.getDoc()
    this.pushEvent("save", { source }, (reply) => {
      if (reply.ok) {
        this.savedSource = source
        this.status.set({ dirty: this.editor.getDoc() !== source })
      } else {
        this.console.note(`Couldn't save: ${reply.error}`)
      }
    })
  },

  open(target) {
    const match = /^@?([a-z0-9-]+)\/([a-z][a-z0-9_]*)$/.exec(target || "")
    if (match) window.location.assign(`/@${match[1]}/${match[2]}`)
    else this.console.note("Use :e @handle/val_name")
  },

  setVim(on) {
    writeVim(on)
    this.editor.setVim(on)
    this.status.set({ vim: on, mode: on ? "normal" : null })
  },

  onRuntime(message) {
    const ms = () => Math.round(performance.now() - this.runStartedAt)

    switch (message.type) {
      case "ready":
        this.runtimeReady = true
        this.runCheck()
        return this.status.set({ runtime: "ready", bootMs: message.bootMs })
      case "stdout":
        return this.console.stdout(message.text)
      case "result":
        return this.console.result(message.value, ms())
      case "compile_error": {
        clearTimeout(this.checkTimer)
        this.pinnedVersion = this.editVersion
        const diagnostics = Array.isArray(message.diagnostics)
          ? message.diagnostics.filter((d) => d && Number.isFinite(d.line) && Number.isFinite(d.column))
          : []
        this.editor.showDiagnostics(diagnostics)
        return this.console.compileErrors(diagnostics)
      }
      case "exception":
        return this.console.exception(message.message, message.stacktrace)
      case "status":
        return this.status.set({ runtime: message.status === "running" ? "running" : "ready", processes: message.processes || 0 })
      case "log":
        return this.console.log(message.level, message.message)
      case "vm_restarted":
        this.intellisense.reset()
        this.runtimeReady = true
        this.runCheck()
        this.console.note("Runtime restarted.")
        return this.status.set({ runtime: "ready", processes: 0 })
      case "boot_failed":
        this.intellisense.reset()
        this.runtimeReady = false
        this.status.set({ runtime: "unavailable" })
        return this.console.note(`Runtime unavailable: ${message.message}`, {
          action: { label: "retry", run: () => this.restartRuntime() },
        })
      case "intellisense_reply":
        return this.intellisense.receive(message)
    }
  },

  restartRuntime() {
    this.runtimeReady = false
    this.intellisense.reset()
    this.runtime.destroy()
    this.runtime = createRuntime(this.el)
    this.runtime.onMessage((message) => this.onRuntime(message))
    this.status.set({ runtime: "booting" })
    this.runtime.start()
  },
}
