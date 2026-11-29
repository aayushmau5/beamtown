import { createEditor } from "../editor/create_editor"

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

export const ValEditor = {
  mounted() {
    this.readOnly = this.el.dataset.readOnly === "true"
    this.savedSource = this.el.dataset.source
    this.page = this.el.closest("[data-editor-page]")

    this.editor = createEditor(this.el.querySelector("#editor"), {
      doc: this.savedSource,
      readOnly: this.readOnly,
      vim: readVim(),
      commands: {
        run: () => this.run(),
        stop: () => this.stop(),
        save: () => this.save(),
        focusPreview: () => this.el.querySelector("#preview-pane").focus(),
        focusConsole: () => this.el.querySelector("#console").focus(),
        open: (target) => this.open(target),
        setVim: (on) => this.setVim(on),
      },
    })

    this.onAction = (event) => {
      const action = event.target.closest("[data-action]")?.dataset.action
      if (action === "run") this.run()
      if (action === "stop") this.stop()
      if (action === "save") this.save()
    }
    this.page.addEventListener("click", this.onAction)
    this.editor.focus()
  },

  destroyed() {
    this.page?.removeEventListener("click", this.onAction)
    this.editor?.view.destroy()
  },

  run() {},
  stop() {},

  save() {
    if (this.readOnly) return
    const source = this.editor.getDoc()
    this.pushEvent("save", { source }, (reply) => {
      if (reply.ok) this.savedSource = source
    })
  },

  open(target) {
    const match = /^@?([a-z0-9-]+)\/([a-z][a-z0-9_]*)$/.exec(target || "")
    if (match) window.location.assign(`/@${match[1]}/${match[2]}`)
  },

  setVim(on) {
    writeVim(on)
    this.editor.setVim(on)
  },
}
