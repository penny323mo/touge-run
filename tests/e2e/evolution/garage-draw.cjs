// Diagnostic alone. Identify the room by its shader uniforms on real WebGL
// draws, never by the HTML readiness flag or the tiny preparation viewport.
// Time here is draw submission. It does not measure display scanout.
module.exports = function watchRoom() {
  const p = WebGL2RenderingContext.prototype
  const room = new WeakSet(), shaders = new WeakSet()
  const draws = []
  let active = false, width = 0, height = 0, kind = ''
  const source = p.shaderSource, attach = p.attachShader, use = p.useProgram, viewport = p.viewport
  p.shaderSource = function (s,text) {
    if (text.includes('tyre_at') && text.includes('car_right')) shaders.add(s)
    return source.call(this,s,text)
  }
  p.attachShader = function (program,shader) {
    if (shaders.has(shader)) room.add(program)
    return attach.call(this,program,shader)
  }
  p.useProgram = function (program) {
    active = room.has(program)
    return use.call(this,program)
  }
  p.viewport = function (x,y,w,h) {
    width=w
    height=h
    return viewport.call(this,x,y,w,h)
  }
  for (const name of ['drawElements','drawArrays','drawElementsInstanced','drawArraysInstanced']) {
    const draw = p[name]
    p[name] = function (...args) {
      const result = draw.apply(this,args)
      if (active && width>64 && height>64 && kind!=='studio') {
        kind='studio'
        draws.push([performance.now(),width,height])
      }
      return result
    }
  }
  window.firstStudio = ()=>draws
}
