extends TestCase


func test_option_defaults_then_persists() -> void:
	SaveService.wipe()
	check(SaveService.option("music", true), "default returned when unset")
	SaveService.set_option("music", false)
	check(not SaveService.option("music", true), "stored value wins over default")
	SaveService._loaded = false
	SaveService._data = {}
	check(not SaveService.option("music", true), "survives a reload from disk")
	SaveService.wipe()
