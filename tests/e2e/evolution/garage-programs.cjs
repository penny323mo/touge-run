// Diagnostic only. Source strings never leave this tab. A family denotes two
// shader texts that are identical after removing specialization #defines.
// No extra GL query or shader compile during a draw.
module.exports = function observePrograms() {
  const proto = WebGL2RenderingContext.prototype
  const source = proto.shaderSource
  const attach = proto.attachShader
  const link = proto.linkProgram
  const programs = new WeakMap()
  const shaders = new WeakMap()
  const shaderBodies = new Map()
  const definitions = []
  const records = []
  function featureNames(text) {
    const switches = []
    const body = text.replace(/^[ \t]*#define[ \t]+(\w+)[^\n]*/gm, (_, key) => {
      switches.push(key)
      return ''
    }).replace(/^\s*\n/gm, '')
    if (!shaderBodies.has(body)) shaderBodies.set(body,shaderBodies.size)
    const family = shaderBodies.get(body)
    return { family, count:switches.length, bytes:text.length,
      flags:switches.filter(key=>/LIGHT|FOG|RADIANCE|SHADOW|AMBIENT|REFLECT|TONEMAP|COLOR|ALPHA|TRANSP|COLOR_PASS|MULTIVIEW/.test(key)) }
  }
  proto.shaderSource = function (shader,text) {
    const result = source.call(this,shader,text)
    const input = featureNames(text)
    shaders.set(shader,definitions.length)
    definitions.push(input)
    return result
  }
  proto.attachShader = function (program,shader) {
    const result = attach.call(this,program,shader)
    if (!programs.has(program)) programs.set(program,[])
    programs.get(program).push(shaders.get(shader))
    return result
  }
  proto.linkProgram = function (program) {
    records.push([Math.round(performance.now()), [...(programs.get(program)||[])]])
    return link.call(this,program)
  }
  const textures = []
  for (const key of ['texImage2D','texSubImage2D','texStorage2D']) {
    const orig = proto[key]
    proto[key] = function (...args) {
      const result = orig.apply(this,args)
      const i = key==='texSubImage2D' ? 4 : 3
      if (Number.isInteger(args[i])&&Number.isInteger(args[i+1]))
        textures.push([Math.round(performance.now()),key,args[i],args[i+1]])
      return result
    }
  }
  window.garagePrograms = () => ({definitions,records,textures})
}
