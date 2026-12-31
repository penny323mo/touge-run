// UI order, including the shared boundary between the two car-picker tabs.
// Keep this expectation separate from the game so missing vehicles fail a run.
const classics = ['gt', 'coupe', 'muscle', 'sedan', 'tofu', 'hyper', 'pod', 'liner']
const expansion = ['sprint', 'roadster', 'apex', 'vector', 'kart', 'formula', 'grandprix', 'moto']
const fleet = [...classics, ...expansion]

function cycleFrom(id) {
  const at = fleet.indexOf(id)
  if (at < 0) throw new RangeError(id)
  return [...fleet.slice(at + 1), ...fleet.slice(0, at + 1)]
}

module.exports = { classics, expansion, fleet, cycleFrom }
