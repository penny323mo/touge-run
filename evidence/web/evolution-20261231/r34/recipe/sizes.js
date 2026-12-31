// Local, read-only WebAssembly size probe. Never touch bytes in linear memory.
// Retain weak references, sample at the same points as the per-second harness.
function monitorMemory() {
  const sources = [], seen = new WeakSet()
  for (const prop of ['instantiate','instantiateStreaming']) {
    const original = WebAssembly[prop]
    if (!original) continue
    WebAssembly[prop] = function (...args) {
      const task = original.apply(this, args)
      task.then(r => {
        const instance = r.instance || r
        for (const entry of Object.values(instance.exports)) {
          if (entry instanceof WebAssembly.Memory && !seen.has(entry)) {
            seen.add(entry)
            sources.push(new WeakRef(entry))
          }
        }
      }, () => {})
      return task
    }
  }
  Object.defineProperty(window, '__sampleWasmSize', {
    value: () => sources.map(weak => weak.deref()?.buffer.byteLength || 0)
  })
}
module.exports = monitorMemory
