export function params(signature) {
  const open = signature.indexOf("(")
  const close = signature.lastIndexOf(")")
  if (open < 0 || close < open) return []
  const out = []
  let depth = 0
  let current = ""
  for (const ch of signature.slice(open + 1, close)) {
    if ("([{".includes(ch)) depth++
    if (")]}".includes(ch)) depth--
    if (ch === "," && depth === 0) {
      out.push(current.trim())
      current = ""
    } else {
      current += ch
    }
  }
  if (current.trim()) out.push(current.trim())
  return out
}

export function pickSignature(functions, arity, activeArg) {
  const sorted = [...functions].sort((a, b) => a.arity - b.arity)
  return (
    sorted.find((fn) => fn.arity - (fn.defaults || 0) <= arity && arity <= fn.arity && fn.arity > activeArg) ||
    sorted.find((fn) => fn.arity > activeArg) ||
    sorted[sorted.length - 1] ||
    null
  )
}

export class Docs {
  constructor(url) {
    this.url = url
    this.index = {}
    this.loading = null
    this.valModules = new Map()
  }

  load() {
    if (!this.loading) {
      this.loading = fetch(this.url)
        .then((response) => (response.ok ? response.json() : null))
        .then((json) => {
          this.index = json && json.modules && typeof json.modules === "object" ? json.modules : {}
        })
        .catch(() => {
          this.index = {}
        })
    }
    return this.loading
  }

  setValSymbols(modules) {
    this.valModules = new Map(modules.map((module) => [module.name, module]))
  }

  module(name) {
    if (!name) return null
    if (this.valModules.has(name)) return this.valModules.get(name)
    return Object.hasOwn(this.index, name) ? this.index[name] : null
  }

  functions(moduleName, name) {
    const module = this.module(moduleName)
    return module && Array.isArray(module.functions) ? module.functions.filter((fn) => fn.name === name) : []
  }

  valModuleNames() {
    return [...this.valModules.keys()]
  }

  moduleNames() {
    return [...new Set([...this.valModules.keys(), ...Object.keys(this.index)])].sort()
  }
}
