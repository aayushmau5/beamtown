const read = (key) => {
  try {
    return localStorage.getItem(key)
  } catch {
    return null
  }
}

const write = (key, value) => {
  try {
    localStorage.setItem(key, value)
  } catch {}
}

export function makeSplit(handle, container, { axis, cssVar, storageKey, min = 20, max = 80 }) {
  const saved = read(storageKey)
  if (saved) container.style.setProperty(cssVar, saved)

  handle.addEventListener("pointerdown", (start) => {
    start.preventDefault()
    handle.setPointerCapture(start.pointerId)
    const box = container.getBoundingClientRect()

    const move = (event) => {
      const ratio = axis === "x" ? (event.clientX - box.left) / box.width : (event.clientY - box.top) / box.height
      const percent = Math.min(max, Math.max(min, ratio * 100))
      container.style.setProperty(cssVar, `${percent.toFixed(1)}%`)
    }

    const up = () => {
      handle.removeEventListener("pointermove", move)
      handle.removeEventListener("pointerup", up)
      handle.removeEventListener("pointercancel", up)
      write(storageKey, container.style.getPropertyValue(cssVar))
    }

    handle.addEventListener("pointermove", move)
    handle.addEventListener("pointerup", up)
    handle.addEventListener("pointercancel", up)
  })
}
