import { ViewPlugin, showTooltip } from "@codemirror/view"
import { StateField, StateEffect } from "@codemirror/state"
import { params, pickSignature } from "./docs"
import { firstSentence } from "./markdown"

export const setSignature = StateEffect.define()

export const signatureField = StateField.define({
  create: () => null,
  update(value, tr) {
    let next = value
    for (const effect of tr.effects) if (effect.is(setSignature)) next = effect.value
    return tr.docChanged ? null : next
  },
  provide: (field) => showTooltip.from(field),
})

const states = new WeakMap()

const stateFor = (view) => {
  if (!states.has(view)) states.set(view, { shown: null, dismissedFor: null })
  return states.get(view)
}

export function dismissSignature(view) {
  const state = stateFor(view)
  state.dismissedFor = state.shown
  view.dispatch({ effects: setSignature.of(null) })
}

export function insideCall(text) {
  let depth = 0
  let quoted = false
  for (let i = 0; i < text.length; i++) {
    const char = text[i]
    if (quoted) {
      if (char === "\\") i++
      else if (char === '"') quoted = false
    } else if (char === '"') quoted = true
    else if (char === "(") depth++
    else if (char === ")" && depth > 0) depth--
  }
  return depth > 0
}

const el = (tag, className, text) => {
  const node = document.createElement(tag)
  node.className = className
  if (text !== undefined) node.textContent = text
  return node
}

export function renderSignature(fn, activeArg) {
  const root = el("div", "bt-tooltip")
  const line = el("pre", "bt-sig")
  line.append(`${fn.name}(`)
  params(fn.signature).forEach((param, index) => {
    if (index > 0) line.append(", ")
    line.append(index === activeArg ? el("span", "bt-active", param) : param)
  })
  line.append(")")
  root.append(line)
  const sentence = firstSentence(fn.doc)
  if (sentence) root.append(el("p", "bt-summary", sentence))
  return root
}

export function signatureHelp({ request, docs }) {
  const plugin = ViewPlugin.fromClass(
    class {
      constructor(view) {
        this.view = view
        this.timer = null
        this.seq = 0
        this.destroyed = false
      }

      update(update) {
        if (!update.docChanged && !update.selectionSet) return
        if (update.docChanged) stateFor(this.view).dismissedFor = null
        this.seq++
        clearTimeout(this.timer)
        this.timer = setTimeout(() => this.refresh(), 120)
      }

      async refresh() {
        const { state } = this.view
        const head = state.selection.main.head
        const seq = ++this.seq
        const info = stateFor(this.view)
        if (!insideCall(state.sliceDoc(Math.max(0, head - 2000), head))) {
          info.shown = null
          if (state.field(signatureField)) this.view.dispatch({ effects: setSignature.of(null) })
          return
        }
        const line = state.doc.lineAt(head)
        const [result] = await Promise.all([
          request("signature", { source: state.doc.toString(), line: line.number, column: head - line.from + 1 }),
          docs.load(),
        ])
        if (this.destroyed || seq !== this.seq) return

        const same = result && info.dismissedFor && info.dismissedFor.module === result.module && info.dismissedFor.name === result.name
        const fn = result && !same ? pickSignature(docs.functions(result.module, result.name), result.arity, result.activeArg) : null
        const tooltip = fn ? { pos: head, above: true, create: () => ({ dom: renderSignature(fn, result.activeArg) }) } : null
        info.shown = fn ? { module: result.module, name: result.name } : null
        if (tooltip || this.view.state.field(signatureField)) this.view.dispatch({ effects: setSignature.of(tooltip) })
      }

      destroy() {
        this.destroyed = true
        clearTimeout(this.timer)
      }
    },
  )

  return [signatureField, plugin]
}
