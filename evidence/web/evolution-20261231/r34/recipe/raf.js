// Diagnostic-only. Timing from the entry and exit of rAF callbacks, without
// changing frame timestamps or asking GL to finish. It does not measure the GPU.
module.exports = function intervals() {
  const raf = window.requestAnimationFrame.bind(window)
  const links = []
  const sample = []
  let start = 0, previous = 0, lastEnd = 0, lastID = -1
  let callbacks = 0, tick = 0, game = 0
  const names = new WeakMap()
  const counts = []
  const register = fn => {
    if (!names.has(fn)) {
      names.set(fn,counts.length)
      counts.push(0)
    }
    return names.get(fn)
  }
  // Register each recurring function once. Limit the list in case the
  // browser user creates a fresh callback every frame.
  window.requestAnimationFrame = function (fn) {
    if (typeof fn !== 'function') return raf(fn)
    const id = counts.length>=32 && !names.has(fn) ? -1 : register(fn)
    return raf(now => {
      if(!window.monitor) return fn.call(window,now)
      if(id>=0) counts[id]++
      const enter = performance.now()
      start ||= enter
      const gap = lastEnd ? enter-lastEnd : 0
      const frame = previous ? enter-previous : 0
      if(gap>24) links.push([Math.round(enter), 'between',gap, lastID, id, document.visibilityState])
      if (frame>0) tick++
      previous=enter
      callbacks++
      const previousState=window.__tougeRun
      try{
        return fn.call(window,now)
      } finally {
        const leave=performance.now()
        const changed=previousState!==window.__tougeRun
        if(changed) game++
        if(leave-enter>15) links.push([Math.round(leave),'callback',leave-enter,id,changed,document.visibilityState])
        if(leave-enter>15||gap>24||changed&&sample.length===0) {
          sample.push([Math.round(enter),now,Math.round(leave),window.__tougeRun?.run?.progress,window.__sampleWasmSize()])
        }
        lastEnd=leave
        lastID=id
      }
    })
  }
  window.phaseProbe=()=>({start,lastEnd,tick,callbacks,game,counts,links,sample})
}
