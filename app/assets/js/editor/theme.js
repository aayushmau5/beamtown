import { EditorView } from "@codemirror/view"
import { HighlightStyle, syntaxHighlighting } from "@codemirror/language"
import { tags as t } from "@lezer/highlight"

const paperTheme = EditorView.theme({
  "&": {
    height: "100%",
    backgroundColor: "var(--color-paper-raised)",
    color: "var(--color-ink)",
    fontSize: "14px",
  },
  ".cm-scroller": { fontFamily: "var(--font-mono)", lineHeight: "1.6" },
  ".cm-content": { padding: "16px 0", caretColor: "var(--color-vermilion)" },
  ".cm-gutters": {
    backgroundColor: "var(--color-paper-raised)",
    color: "var(--color-gutter)",
    border: "none",
    paddingLeft: "8px",
  },
  ".cm-activeLine": { backgroundColor: "color-mix(in srgb, var(--color-rule) 35%, transparent)" },
  ".cm-activeLineGutter": { backgroundColor: "transparent", color: "var(--color-ink)" },
  ".cm-cursor": { borderLeft: "2px solid var(--color-vermilion)" },
  ".cm-fat-cursor": { background: "color-mix(in srgb, var(--color-vermilion) 70%, transparent) !important" },
  "&:not(.cm-focused) .cm-fat-cursor": { background: "none !important", outline: "1px solid var(--color-vermilion)" },
  ".cm-selectionBackground, &.cm-focused .cm-selectionBackground": {
    backgroundColor: "color-mix(in srgb, var(--color-vermilion) 18%, transparent) !important",
  },
  ".cm-panels-bottom": { borderTop: "1px solid var(--color-ink)", backgroundColor: "var(--color-paper)" },
  ".cm-vim-panel input": { fontFamily: "var(--font-mono)", color: "var(--color-ink)" },
  ".cm-lintRange-error": {
    backgroundImage: "none",
    textDecoration: "underline wavy var(--color-vermilion)",
    textUnderlineOffset: "3px",
  },
  ".cm-tooltip": {
    backgroundColor: "var(--color-paper)",
    border: "1px solid var(--color-ink)",
    fontFamily: "var(--font-mono)",
  },
  ".cm-lintRange-warning": {
    backgroundImage: "none",
    textDecoration: "underline dotted var(--color-ink-muted)",
    textUnderlineOffset: "3px",
  },
  ".cm-tooltip-autocomplete > ul": { fontFamily: "var(--font-mono)", maxHeight: "16rem" },
  ".cm-tooltip-autocomplete > ul > li": { padding: "1px 8px" },
  ".cm-tooltip-autocomplete > ul > li[aria-selected]": {
    backgroundColor: "var(--color-ink)",
    color: "var(--color-paper)",
  },
  ".cm-completionDetail": { color: "var(--color-ink-muted)", fontStyle: "normal", marginLeft: "1.5em" },
  ".cm-tooltip-autocomplete > ul > li[aria-selected] .cm-completionDetail": { color: "var(--color-rule)" },
  ".cm-completionInfo": { padding: "6px 8px", maxWidth: "32rem" },
  ".bt-tooltip": {
    maxWidth: "36rem",
    maxHeight: "20rem",
    overflow: "auto",
    padding: "8px 10px",
    fontSize: "12px",
    lineHeight: "1.5",
  },
  ".bt-tooltip pre, .cm-completionInfo pre": {
    margin: "2px 0",
    whiteSpace: "pre-wrap",
    fontFamily: "var(--font-mono)",
  },
  ".bt-title": { fontFamily: "var(--font-serif)", fontSize: "16px", marginBottom: "2px" },
  ".bt-spec": { color: "var(--color-slate)" },
  ".bt-active": { color: "var(--color-vermilion)" },
  ".bt-deprecated": { color: "var(--color-vermilion)", margin: "4px 0" },
  ".bt-summary": { color: "var(--color-ink-muted)", margin: "2px 0 0" },
  ".bt-doc p": { margin: "4px 0" },
  ".bt-doc h4": { fontFamily: "var(--font-serif)", fontSize: "15px", margin: "6px 0 2px" },
  ".bt-doc ul": { margin: "4px 0", paddingLeft: "1.2em", listStyle: "disc" },
  ".bt-doc code": {
    backgroundColor: "color-mix(in srgb, var(--color-rule) 45%, transparent)",
    padding: "0 3px",
  },
  ".bt-doc pre": { backgroundColor: "var(--color-paper-raised)", padding: "4px 6px" },
}, { dark: false })

const paperHighlight = HighlightStyle.define([
  { tag: [t.keyword, t.controlKeyword, t.definitionKeyword, t.operatorKeyword, t.moduleKeyword], color: "var(--color-vermilion)" },
  { tag: [t.string, t.special(t.string), t.regexp, t.character], color: "var(--color-moss)" },
  { tag: [t.atom, t.bool, t.null, t.number, t.integer, t.float, t.special(t.variableName), t.propertyName], color: "var(--color-slate)" },
  { tag: [t.comment, t.lineComment, t.docComment, t.docString], color: "var(--color-ink-muted)", fontStyle: "italic" },
  { tag: [t.namespace, t.typeName, t.className], color: "var(--color-ink)", fontWeight: "500" },
  { tag: [t.operator, t.punctuation, t.bracket], color: "var(--color-ink-muted)" },
])

export const paper = [paperTheme, syntaxHighlighting(paperHighlight)]
