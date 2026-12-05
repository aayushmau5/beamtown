import { EditorView } from "@codemirror/view"
import { Prec } from "@codemirror/state"
import { acceptCompletion, closeCompletion, completionStatus, moveCompletionSelection, startCompletion } from "@codemirror/autocomplete"
import { docsTooltipField, setDocsTooltip } from "./hover"
import { signatureField, dismissSignature } from "./signature"

const completionAction = (event, view) => {
  if (completionStatus(view.state) !== "active") return null
  if (event.key === "Escape") return () => closeCompletion(view)
  if (event.key === "Tab" || event.key === "Enter") return () => acceptCompletion(view)
  if (event.key === "ArrowDown" || (event.ctrlKey && event.key === "n")) return () => moveCompletionSelection(true)(view)
  if (event.key === "ArrowUp" || (event.ctrlKey && event.key === "p")) return () => moveCompletionSelection(false)(view)
  return null
}

export const intellisenseKeys = Prec.highest(
  EditorView.domEventHandlers({
    keydown(event, view) {
      if (event.key === "Escape" && view.state.field(docsTooltipField, false)) {
        view.dispatch({ effects: setDocsTooltip.of(null) })
      }

      if (event.key === "Escape" && view.state.field(signatureField, false)) {
        dismissSignature(view)
      }

      if (event.ctrlKey && event.key === " ") {
        startCompletion(view)
        event.preventDefault()
        return true
      }

      const action = completionAction(event, view)
      if (!action || !action()) return false
      event.preventDefault()
      return true
    },
  }),
)
