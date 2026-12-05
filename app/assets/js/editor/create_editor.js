import { EditorState, Compartment } from "@codemirror/state"
import { EditorView, lineNumbers, highlightActiveLine, highlightActiveLineGutter, drawSelection, keymap } from "@codemirror/view"
import { defaultKeymap, history, historyKeymap, indentWithTab } from "@codemirror/commands"
import { indentOnInput, bracketMatching } from "@codemirror/language"
import { setDiagnostics, lintGutter } from "@codemirror/lint"
import { vim, getCM } from "@replit/codemirror-vim"
import { elixir } from "codemirror-lang-elixir"
import { paper } from "./theme"
import { installCommands, standardKeys } from "./commands"

export function createEditor(parent, { doc, readOnly, vim: vimOn, commands, onChange, onCursor, onModeChange, extensions = [] }) {
  const vimSlot = new Compartment()
  const readOnlySlot = new Compartment()

  installCommands(commands)

  const listener = EditorView.updateListener.of((update) => {
    if (update.docChanged) onChange?.(update.state.doc.toString())
    if (update.selectionSet || update.docChanged) {
      const head = update.state.selection.main.head
      const line = update.state.doc.lineAt(head)
      onCursor?.({ line: line.number, column: head - line.from + 1 })
    }
  })

  const view = new EditorView({
    parent,
    state: EditorState.create({
      doc,
      extensions: [
        vimSlot.of(vimOn ? vim() : []),
        lineNumbers(),
        highlightActiveLine(),
        highlightActiveLineGutter(),
        drawSelection(),
        history(),
        indentOnInput(),
        bracketMatching(),
        lintGutter(),
        elixir(),
        paper,
        standardKeys,
        keymap.of([...defaultKeymap, ...historyKeymap, indentWithTab]),
        readOnlySlot.of(EditorState.readOnly.of(readOnly)),
        listener,
        ...extensions,
      ],
    }),
  })

  const watchMode = () => {
    const cm = getCM(view)
    if (!cm) return onModeChange?.(null)
    onModeChange?.("normal")
    cm.on("vim-mode-change", ({ mode, subMode }) => onModeChange?.(subMode ? `${mode} ${subMode}` : mode))
  }

  watchMode()

  return {
    view,
    getDoc: () => view.state.doc.toString(),
    focus: () => view.focus(),
    setVim(on) {
      view.dispatch({ effects: vimSlot.reconfigure(on ? vim() : []) })
      watchMode()
    },
    setReadOnly(on) {
      view.dispatch({ effects: readOnlySlot.reconfigure(EditorState.readOnly.of(on)) })
    },
    showDiagnostics(list) {
      const doc = view.state.doc
      const diagnostics = list.map(({ line, column, severity, message }) => {
        const safeLine = doc.line(Math.min(Math.max(line, 1), doc.lines))
        const from = Math.min(safeLine.from + Math.max(column - 1, 0), safeLine.to)
        return { from, to: Math.max(from, safeLine.to), severity: severity || "error", message }
      })
      view.dispatch(setDiagnostics(view.state, diagnostics))
    },
    goTo(line, column = 1) {
      if (!Number.isFinite(line) || !Number.isFinite(column)) return
      const doc = view.state.doc
      const target = doc.line(Math.min(Math.max(line, 1), doc.lines))
      const pos = Math.min(target.from + Math.max(column, 1) - 1, target.to)
      view.dispatch({ selection: { anchor: pos }, scrollIntoView: true })
      view.focus()
    },
  }
}
