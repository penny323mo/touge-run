// Listen to the room and the vehicle separately. No GL queries or readbacks
// during the timing run. capture=true is a separate, unscored evidence run.
module.exports = function watchVehicle(capture) {
  const p = WebGL2RenderingContext.prototype
  const shaders = new WeakMap(), programs = new WeakMap()
  const markers = {}, pictures = {}, problems = [], wait = []
  let width = 0, height = 0, active = '', finished = false
  for (const name of ['shaderSource', 'attachShader', 'useProgram', 'viewport']) {
    const fn = p[name]
    p[name] = function (...args) {
      const [object, input, w, h] = args
      if (name === 'shaderSource') {
        if (input.includes('tyre_at') && input.includes('car_right')) shaders.set(object, 'floor')
        if (input.includes('world_to_room') && input.includes('pigment') && input.includes('glass_panel'))
          shaders.set(object, 'coachwork')
      } else if (name === 'attachShader' && shaders.has(input)) {
        programs.set(object, shaders.get(input))
      } else if (name === 'useProgram') active = programs.get(object) || ''
      else if (name === 'viewport') {
        width = w
        height = h
      }
      return fn.apply(this, args)
    }
  }
  function glass(gl) {
    // Query the linked program, never assume the material block layout.
    const program = gl.getParameter(gl.CURRENT_PROGRAM)
    const amount = gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS)
    for (let id = 0; id < amount; id++) {
      const uniform = gl.getActiveUniform(program, id)
      if (!uniform.name.includes('glass_panel')) continue
      const block = gl.getActiveUniforms(program, [id], gl.UNIFORM_BLOCK_INDEX)[0]
      if (block < 0) return !!gl.getUniform(program, gl.getUniformLocation(program, uniform.name))
      const offset = gl.getActiveUniforms(program, [id], gl.UNIFORM_OFFSET)[0]
      const slot = gl.getActiveUniformBlockParameter(program, block, gl.UNIFORM_BLOCK_BINDING)
      const buffer = gl.getIndexedParameter(gl.UNIFORM_BUFFER_BINDING, slot)
      const base = gl.getIndexedParameter(gl.UNIFORM_BUFFER_START, slot)
      if (!buffer || offset < 0) throw Error('Missing material block')
      const old = gl.getParameter(gl.COPY_READ_BUFFER_BINDING)
      const data = new Int32Array(1)
      try {
        gl.bindBuffer(gl.COPY_READ_BUFFER, buffer)
        gl.getBufferSubData(gl.COPY_READ_BUFFER, base + offset, data)
      } finally {
        gl.bindBuffer(gl.COPY_READ_BUFFER, old)
      }
      return data[0] !== 0
    }
    throw Error('No active glass_panel uniform on studio coat')
  }
  function mark(tag, gl, count) {
    if (markers[tag]) return
    markers[tag] = { submitted: performance.now(), width, height, count }
    wait.push(tag)
    if (wait.length > 1) return
    // This runs when the engine returns to JS, before the compositor may
    // discard the drawing buffer. It is not a presentation timestamp.
    queueMicrotask(() => {
      const tags = wait.splice(0)
      const ended = performance.now()
      for (const name of tags) markers[name].taskEnded = ended
      if (capture) {
        pictures[tag] = gl.canvas.toDataURL('image/png')
        for (const name of tags) markers[name].picture = tag
      }
    })
  }
  for (const name of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced']) {
    const fn = p[name]
    p[name] = function (...args) {
      const result = fn.apply(this, args)
      if (finished || !active || width <= 64 || height <= 64) return result
      const count = args[name.startsWith('drawArrays') ? 2 : 1]
      if (!count || (name.endsWith('Instanced') && !args[args.length - 1])) return result
      mark(active, this, count)
      if (capture && active === 'coachwork' && !problems.length && !(markers.paint && markers.glass)) {
        try {
          mark(glass(this) ? 'glass' : 'paint', this, count)
        } catch (error) {
          problems.push(error.message)
        }
      }
      return result
    }
  }
  window.readEntry = () => {
    finished = true
    return { markers, pictures, problems }
  }
}
