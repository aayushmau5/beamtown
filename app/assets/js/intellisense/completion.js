import { autocompletion } from "@codemirror/autocomplete"
import { syntaxTree } from "@codemirror/language"
import { firstSentence } from "./markdown"

const LITERAL = /^(QuotedContent|Comment|String|Charlist|Sigil|StringSigil|Char|QuotedAtom|QuotedKeyword)$/

const inLiteral = (state, pos) => {
  for (let node = syntaxTree(state).resolveInner(pos, -1); node; node = node.parent) {
    if (node.name === "Interpolation") return false
    if (LITERAL.test(node.name)) return true
  }
  return false
}

const NAME = /^[A-Za-z_][A-Za-z0-9_]*[?!]?$/
const TYPES = { variable: "variable", module: "namespace", function: "function", macro: "keyword" }

const group = (functions, module) => {
  const items = new Map()
  for (const fn of functions) {
    const item = items.get(fn.name) || { label: fn.name, kind: fn.kind, module, name: fn.name, arities: [] }
    if (!item.arities.includes(fn.arity)) item.arities.push(fn.arity)
    items.set(fn.name, item)
  }
  return [...items.values()].map((item) => ({ ...item, arities: item.arities.sort((a, b) => a - b) })).sort((a, b) => a.name.localeCompare(b.name))
}

export function fallback(before, docs) {
  const dot = /([A-Z][A-Za-z0-9_.]*)\.([a-z_][A-Za-z0-9_?!]*)?$/.exec(before)
  if (dot) {
    const module = docs.module(dot[1])
    const hint = dot[2] || ""
    return module ? group(module.functions.filter((fn) => fn.name.startsWith(hint)), dot[1]) : []
  }

  const alias = /(?:^|[^A-Za-z0-9_.])([A-Z][A-Za-z0-9_]*)$/.exec(before)
  if (alias) {
    return docs
      .moduleNames()
      .filter((name) => !name.includes(".") && name.startsWith(alias[1]))
      .map((name) => ({ label: name, kind: "module", module: name, name, arities: [] }))
  }

  const local = /(?:^|[^A-Za-z0-9_.:@])([a-z_][A-Za-z0-9_?!]*)$/.exec(before)
  if (local) {
    const kernel = docs.module("Kernel")
    return kernel ? group(kernel.functions.filter((fn) => fn.name.startsWith(local[1])), "Kernel") : []
  }

  return []
}

const toOption = (item, docs) => {
  const functions = item.kind === "module" || !item.module ? [] : docs.functions(item.module, item.name)
  const module = item.kind === "module" ? docs.module(item.module || item.name) : null
  const doc = functions.find((fn) => fn.doc)?.doc || module?.doc || ""
  const signature = functions[0]?.signature || ""

  return {
    label: item.name,
    displayLabel: item.arities.length ? `${item.name}/${item.arities.join(",")}` : item.label,
    type: TYPES[item.kind],
    detail: firstSentence(doc),
    info: signature
      ? () => {
          const dom = document.createElement("pre")
          dom.textContent = signature
          return dom
        }
      : undefined,
    apply: item.name,
  }
}

export function completion({ request, docs }) {
  const source = async (context) => {
    if (!context.explicit && inLiteral(context.state, context.pos)) return null

    const word = context.matchBefore(/(?:[A-Za-z_][A-Za-z0-9_]*[?!]?)?/)
    const from = word ? word.from : context.pos
    const typed = word ? word.text : ""
    const before = context.state.sliceDoc(Math.max(0, context.pos - 300), context.pos)
    const afterDot = /[A-Za-z0-9_?!)\]}]\.[A-Za-z0-9_?!]*$/.test(before)
    if (!context.explicit && !afterDot && typed.length < 2) return null

    const line = context.state.doc.lineAt(context.pos)
    const [items] = await Promise.all([
      request("complete", { source: context.state.doc.toString(), line: line.number, column: context.pos - line.from + 1 }),
      docs.load(),
    ])
    if (context.aborted) return null

    const list = (items ?? fallback(before, docs)).filter((item) => NAME.test(item.name))
    if (!list.length) return null
    return { from, options: list.map((item) => toOption(item, docs)), filter: false }
  }

  return autocompletion({
    override: [source],
    activateOnTyping: true,
    defaultKeymap: false,
    closeOnBlur: true,
    maxRenderedOptions: 100,
  })
}
