class_name JobKioskPanel
extends NodePanel
## A public job kiosk: jobs on offer (reputation permitting) and courier runs.


func _build() -> void:
	heading("Jobs on offer · reputation %d" % career.reputation)
	var offers := JobBoard.offers(career)
	for i in offers.size():
		var j: JobDef = offers[i]
		var text := "%s\n%s\n%s · grade %d · pays %d Credits (%d clean) · %d karma%s" % [j.title, j.briefing, j.host.display_name,
			j.host.grade, CareerRules.job_pay(j, false), CareerRules.job_pay(j, true), CareerRules.job_karma(j, false),
			("\nNote: " + j.complication) if j.complication != "" else ""]
		row(text, "Take job", "Take_%d" % i, _take.bind(j))
	for j in JobBoard.all_jobs(career):
		if not career.can_take(j):
			line("Locked: %s (%s, grade %d) needs reputation %d." % [j.title, j.host.display_name, j.host.grade, CareerRules.min_reputation(j)],
				Color(0.55, 0.6, 0.7))
	heading("Courier runs")
	var left := career.couriers_left()
	row("Carry a data packet across the DeepNet to another public node before the timer runs out. No map travel while you carry it. %d of %d packets left until your next run." % [left, Career.COURIERS_PER_RUN],
		"Take a packet", "Courier", func(): courier_requested.emit(), left > 0)


func _take(j: JobDef) -> void:
	job_taken.emit(j)
	say("Job taken: %s. Go to %s's gate and press E." % [j.title, j.host.display_name])
