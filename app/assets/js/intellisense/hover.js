import { hoverTooltip, showTooltip } from "@codemirror/view"
import { StateField, StateEffect } from "@codemirror/state"
import { renderMarkdown } from "./markdown"
import { setSignature } from "./signature"

export const setDocsTooltip = StateEffect.define()

export const docsTooltipField = StateField.define({
  create: () => null,
  update(value, tr) {
    for (const effect of tr.effects) if (effect.is(setDocsTooltip)) return effect.value
    return tr.docChanged || tr.selection ? null : value
  },
  provide: (field) => showTooltip.from(field),
})

const isChar = (c) => /[A-Za-z0-9_?!.]/.test(c)

export function symbolAt(state, pos) {
  const line = state.doc.lineAt(pos)
  const text = line.text
  const at = pos - line.from
  let start = at
  while (start > 0 && isChar(text[start - 1])) start--
  let end = at
  while (end < text.length && isChar(text[end]) && text[end] !== ".") end++
  const span = text.slice(start, end)
  const raw = span.replace(/^\.+/, "")
  if (!/^[A-Za-z_]/.test(raw)) return null
  const parts = raw.split(".")
  const last = parts[parts.length - 1]
  if (!last) return null
  const from = line.from + start + (span.length - raw.length)
  const to = line.from + end
  if (/^[A-Z]/.test(last)) return { module: raw, name: null, from, to }
  return { module: parts.length > 1 ? parts.slice(0, -1).join(".") : null, name: last, from, to }
}

export function lookup(symbol, docs) {
  if (!symbol) return null

  if (!symbol.name) {
    const module = docs.module(symbol.module)
    return module ? { title: symbol.module, signatures: [], specs: [], doc: module.doc || "", deprecated: "" } : null
  }

  let moduleName = symbol.module || "Kernel"
  let functions = docs.functions(moduleName, symbol.name)

  if (!symbol.module && !functions.length) {
    for (const name of ["Kernel.SpecialForms", ...docs.valModuleNames()]) {
      functions = docs.functions(name, symbol.name)
      if (functions.length) {
        moduleName = name
        break
      }
    }
  }

  if (!functions.length) return null

  return {
    title: `${moduleName}.${symbol.name}`,
    signatures: functions.map((fn) => fn.signature),
    specs: functions.flatMap((fn) => fn.specs || []),
    doc: functions.find((fn) => fn.doc)?.doc || "",
    deprecated: functions.find((fn) => fn.deprecated)?.deprecated || "",
  }
}

const el = (tag, className, text) => {
  const node = document.createElement(tag)
  node.className = className
  if (text !== undefined) node.textContent = text
  return node
}

export function renderDocs(entry) {
  const root = el("div", "bt-tooltip")
  root.append(el("div", "bt-title", entry.title))
  for (const signature of entry.signatures) root.append(el("pre", "bt-sig", signature))
  for (const spec of entry.specs) root.append(el("pre", "bt-spec", spec))
  if (entry.deprecated) root.append(el("p", "bt-deprecated", `Deprecated: ${entry.deprecated}`))
  if (entry.doc) root.append(renderMarkdown(entry.doc))
  return root
}

export function docsHover({ docs }) {
  return [
    docsTooltipField,
    hoverTooltip(async (view, pos) => {
      const symbol = symbolAt(view.state, pos)
      if (!symbol) return null
      await docs.load()
      const entry = lookup(symbol, docs)
      return entry ? { pos: symbol.from, end: symbol.to, above: true, create: () => ({ dom: renderDocs(entry) }) } : null
    }),
  ]
}

export async function showDocsAtCursor(view, docs) {
  const head = view.state.selection.main.head
  const symbol = symbolAt(view.state, head) || (head > 0 ? symbolAt(view.state, head - 1) : null)
  await docs.load()
  const entry = lookup(symbol, docs)
  if (!entry || view.state.selection.main.head !== head) return
  view.dispatch({ effects: [setDocsTooltip.of({ pos: head, above: true, create: () => ({ dom: renderDocs(entry) }) }), setSignature.of(null)] })
}
