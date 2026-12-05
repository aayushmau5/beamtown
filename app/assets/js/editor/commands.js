import { Vim } from "@replit/codemirror-vim"
import { keymap } from "@codemirror/view"

let handlers = {}
let installed = false

const call = (name, ...args) => handlers[name]?.(...args)

export function installCommands(next) {
  handlers = next
  if (installed) return
  installed = true

  Vim.defineEx("write", "w", () => call("save"))
  Vim.defineEx("run", "run", () => call("run"))
  Vim.defineEx("stop", "stop", () => call("stop"))
  Vim.defineEx("edit", "e", (_cm, params) => call("open", params.args?.[0]))
  Vim.defineEx("vim", "vim", () => setTimeout(() => call("setVim", true)))
  Vim.defineEx("novim", "novim", () => setTimeout(() => call("setVim", false)))

  Vim.unmap("<Space>")

  const leader = [
    ["<Space>r", "btRun", "run"],
    ["<Space>s", "btStop", "stop"],
    ["<Space>p", "btPreview", "focusPreview"],
    ["<Space>c", "btConsole", "focusConsole"],
  ]

  for (const [keys, action, handler] of leader) {
    Vim.defineAction(action, () => call(handler))
    Vim.mapCommand(keys, "action", action, {}, { context: "normal" })
  }

  Vim.defineAction("btDocs", () => call("docs"))
  Vim.mapCommand("K", "action", "btDocs", {}, { context: "normal" })
}

export const standardKeys = keymap.of([
  { key: "Mod-Enter", run: () => (call("run"), true) },
  { key: "Mod-s", run: () => (call("save"), true), preventDefault: true },
  { key: "Mod-.", run: () => (call("stop"), true) },
  { key: "Mod-i", run: () => (call("docs"), true) },
])
