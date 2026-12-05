const el = (tag, text) => {
  const node = document.createElement(tag)
  if (text !== undefined) node.textContent = text
  return node
}

const MAX_LINKED = 4000
const BULLET = /^\s*[-*] /
const ORDERED = /^\s*\d+\. /

const inline = (parent, text) => {
  const flat = text.length > MAX_LINKED ? text : text.replace(/\[([^\]]+)\]\([^)]*\)/g, "$1")
  for (const part of flat.split(/(`[^`]+`)/)) {
    if (part.length > 1 && part.startsWith("`") && part.endsWith("`")) parent.append(el("code", part.slice(1, -1)))
    else if (part) parent.append(text.length > MAX_LINKED ? part : part.replace(/\*\*([^*]+)\*\*/g, "$1"))
  }
  return parent
}

const BLOCK_START = /^(```|#{1,6} |\s*[-*] |\s*\d+\. | {4}\S)/

const readList = (lines, start, marker) => {
  const items = []
  let i = start
  while (i < lines.length) {
    if (marker.test(lines[i])) items.push(lines[i++].replace(marker, ""))
    else if (/^ {2,}\S/.test(lines[i]) && !BULLET.test(lines[i]) && !ORDERED.test(lines[i])) items[items.length - 1] += " " + lines[i++].trim()
    else break
  }
  return { items, next: i }
}

export function renderMarkdown(text) {
  const root = el("div")
  root.className = "bt-doc"
  const lines = String(text || "").split("\n")
  let i = 0

  while (i < lines.length) {
    const line = lines[i]

    if (/^```/.test(line)) {
      const code = []
      i++
      while (i < lines.length && !/^```/.test(lines[i])) code.push(lines[i++])
      i++
      root.append(el("pre", code.join("\n")))
    } else if (/^ {4}\S/.test(line)) {
      const code = []
      while (i < lines.length && (/^ {4}/.test(lines[i]) || lines[i] === "")) code.push(lines[i++].slice(4))
      root.append(el("pre", code.join("\n").replace(/\n+$/, "")))
    } else if (/^#{1,6} /.test(line)) {
      root.append(inline(el("h4"), line.replace(/^#+ /, "")))
      i++
    } else if (BULLET.test(line) || ORDERED.test(line)) {
      const { items, next } = readList(lines, i, BULLET.test(line) ? BULLET : ORDERED)
      const list = el(BULLET.test(line) ? "ul" : "ol")
      for (const item of items) list.append(inline(el("li"), item))
      root.append(list)
      i = next
    } else if (line.trim() === "") {
      i++
    } else {
      const paragraph = []
      while (i < lines.length && lines[i].trim() !== "" && !BLOCK_START.test(lines[i])) paragraph.push(lines[i++].trim())
      root.append(inline(el("p"), paragraph.join(" ")))
    }
  }

  return root
}

export function firstSentence(text) {
  const paragraph = String(text || "").split(/\n\s*\n/)[0].replace(/\s+/g, " ").replace(/`/g, "").trim()
  const match = /^(.*?[.!?])(\s|$)/.exec(paragraph)
  return (match ? match[1] : paragraph).slice(0, 160)
}
