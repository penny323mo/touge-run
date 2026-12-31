extends SceneTree
## G01. Three fresh processes, one dedicated synthetic profile. Never open the
## normal save file. Run seed on the baseline, extend/load with the candidate.
const OLD := ["gt","coupe","muscle","sedan","tofu","hyper","pod","liner"]
const NEW := ["sprint","roadster","apex","vector","kart","formula","grandprix","moto"]
const TRACK := "TRK-15"
const WEEK := 2973
var failures := []


func _initialize() -> void:
	var path := OS.get_environment("TMPDIR").simplify_path()
	if DisplayServer.get_name()!="headless" or not path.is_absolute_path() or not "/agent-tmp/TougeRun/" in path or OS.get_environment("GUIA_TEST_PROFILE")!="isolated" or not OS.get_user_data_dir().begins_with(path+"/"):
		quit(2)
		return
	var stage := String(OS.get_cmdline_user_args()[0])
	SaveService.PATH = "user://garage-synthetic-g01.json"
	if stage=="seed":
		if FileAccess.file_exists(SaveService.PATH):
			printerr("Create a fresh profile for this test.")
			quit(2)
			return
		ControlPrefs.steer_level=7
		ControlPrefs.brake_level=4
		ControlPrefs.racing_line=false
		ControlPrefs.corner_cues=true
		ControlPrefs.save()
		for j in 3:
			if not SaveService.save_round(MountainSeries.record_key(MountainSeries.WEEKLY,WEEK),j,90000+j*1000,"gt"):
				failures.append("week seed failed")
		for i in OLD.size():
			write_row(OLD[i],i)
	verify(OLD,0)
	if stage=="expand":
		for i in NEW.size():
			var id: String = NEW[i]
			if SaveService.best_ms(TRACK,id)!=0 or CarCatalog.paint_index(id)!=0:
				failures.append(id+" unexpectedly reused a record or paint")
			write_row(id,i+OLD.size())
	if stage!="seed":
		verify(NEW,OLD.size())
		verify(OLD,0)
	ControlPrefs.load_saved(true)
	if ControlPrefs.steer_level!=7 or ControlPrefs.brake_level!=4 or ControlPrefs.racing_line or not ControlPrefs.corner_cues:
		failures.append("assist migration changed current settings")
	if SaveService.weekly_badges()!=1 or MountainSeries.progress(MountainSeries.WEEKLY,WEEK)!=[90000,91000,92000]:
		failures.append("weekly record changed")
	print(JSON.stringify({"weekly_badges":SaveService.weekly_badges(),"assists":[ControlPrefs.steer_level,ControlPrefs.brake_level,ControlPrefs.racing_line,ControlPrefs.corner_cues],"stage":stage,"failures":failures,"classic":OLD.size(),"new":0 if stage=="seed" else NEW.size(),"save_hash":FileAccess.get_sha256(SaveService.PATH)}))
	quit(1 if failures else 0)


func write_row(id: String, i: int) -> void:
	var replay := GhostRun.new()
	for n in 40:
		replay.record(n*.1,Vector3(i,n*.5,-n),.01*n)
	# Slot zero is the filename used by pre-alternate saves.
	if i==0 and not replay.save(TRACK,id,0):
		failures.append("legacy slot seed failed")
	var row := SaveService.save_result(TRACK,id,250000-i*1700,200+i,[70000+i,167000+i],250000-i*1700,null if i==0 else replay,{},i+1)
	var traffic := SaveService.save_result(TRACK+"-TRF",id,255000-i*1300,0,[],0,null,{},0,Vector2i(i+3,i+1))
	if not row.ok or not traffic.ok or not CarCatalog.set_paint_index(id,i%4+1):
		failures.append(id+" did not publish test data")


func verify(ids: Array, offset: int) -> void:
	for j in ids.size():
		var i := offset+j
		var id: String = ids[j]
		var ok: bool = CarCatalog.get_def(id).id==id and SaveService.best_ms(TRACK,id)==250000-i*1700
		ok = ok and SaveService.best_drift(TRACK,id)==200+i and SaveService.best_link(TRACK,id)==i+1
		ok = ok and SaveService.best_passes(TRACK+"-TRF",id)==Vector2i(i+3,i+1) and SaveService.best_passes(TRACK,id)==Vector2i.ZERO and CarCatalog.paint_index(id)==i%4+1
		var ghost := GhostRun.load_run(TRACK,id)
		ok=ok and ghost!=null and ghost.count()==40 and SaveService.replay_slot(TRACK,id)==(0 if i==0 else 1)
		ok=ok and (ghost.sample(3.9).pos as Vector3).is_equal_approx(Vector3(i,19.5,-39.))
		var splits := SaveService.best_splits(TRACK,id)
		ok = ok and splits.size()==2 and int(splits[0])==70000+i and int(splits[1])==167000+i
		if not ok:
			failures.append(id+" values lost")
