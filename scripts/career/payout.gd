class_name Payout
extends RefCounted
## What a finished run is worth to your career (rules sheet §10): Credits,
## karma, reputation, and the damage you carry home.

var outcome: StringName = &""
var credits := 0
var karma := 0
var reputation := 0
var clean := false
var lines: PackedStringArray = []


## Pays a job run into the career. `job` may be null for a free run (no
## client); then only damage and the run count change.
static func apply(career: Career, job: JobDef, run: RunState, p_outcome: StringName) -> Payout:
	var p := Payout.new()
	var the_job := job
	p.outcome = p_outcome
	var host := run.host
	var first: int = host.tally_sheet[0].at if host.tally_sheet.size() > 0 else 9999
	p.clean = run.tally.value < first
	career.runs += 1
	career.flags["last_outcome"] = String(p_outcome)
	career.body_damage = run.body.filled
	# A crash spends the persona track (the dumpshock hit your body instead).
	career.persona_damage = 0 if run.persona.is_full() else run.persona.filled
	career.flags.erase("in_run")
	p.lines.append_array(Intel.after_run(career))   # old grudges cool first; this run's heat lands in full
	var got_it := p_outcome == &"success" and run.has_file
	# Paydata comes home if you got out on your own feet (not forced out).
	if run.paydata_units > 0:
		if p_outcome == &"success" or p_outcome == &"failed":
			career.add_paydata(host, run.paydata_units)
			p.lines.append("Paydata: %d unit%s, worth %d Credits at the Exchange." % [run.paydata_units, "s" if run.paydata_units != 1 else "",
				CareerRules.paydata_value(host.grade, run.paydata_units)])
		else:
			p.lines.append("The paydata was lost when you were thrown out.")
	# Dirt comes home the same way.
	if not run.dug.is_empty():
		if p_outcome == &"success" or p_outcome == &"failed":
			var found := 0
			for f in run.dug:
				for nf in Intel.add_fact(career, f, "Dug up in %s" % host.display_name):
					found += 1
					if Lore.fact_kind(nf) == "connection":
						p.lines.append("Two secrets fit together: %s" % Lore.fact(nf).text)
			if job != null and job.dirt_on != "" and got_it:
				for f in run.dug:
					if Intel.subject(f).person == job.dirt_on and Intel.has_fact(career, f):
						Intel.dossier(career)[f].used = "sold"     # the client paid for it
			p.lines.append("Dirt: %d secret%s for your intel files (on your server)." % [run.dug.size(), "s" if run.dug.size() != 1 else ""])
		else:
			p.lines.append("The dirt you dug up was lost when you were thrown out.")
	if job != null and job.free:
		if p_outcome == &"dumpshocked":
			p.reputation = CareerRules.REP_DUMPSHOCK
		job = null      # no client: no pay, no reputation either way
	if job != null and job.ruin:
		if got_it:
			var relic := Relics.for_ruin(String(host.id))
			p.karma = host.grade
			p.reputation = 1
			if relic != "" and career.add_item("relics", relic):
				p.lines.append("Relic: %s. %s" % [Relics.ALL[relic].name, Relics.ALL[relic].text])
			else:
				career.add_loot("old backups from %s" % host.display_name, host.grade, 2)
				p.lines.append("Old backups from the vault. Sell them at the Exchange.")
		elif p_outcome == &"dumpshocked":
			p.reputation = CareerRules.REP_DUMPSHOCK
		job = null
	if job != null and job.heist:
		if got_it:
			career.add_loot(job.file_label, host.grade, job.file_size)
			career.remove_lead(String(job.id))
			career.add_item("heists_done", String(job.id))
			career.mark_heist(host, job.file_label)
			p.karma = host.grade
			p.reputation = host.grade
			p.lines.append("You have the %s. Sell it at the Harbour Exchange: about %d Credits." % [job.file_label,
				CareerRules.fence_price(host.grade, job.file_size, career.decker.data_brokerage)])
		elif p_outcome == &"dumpshocked":
			p.reputation = CareerRules.REP_DUMPSHOCK
			p.lines.append("Dumpshocked, and the data is gone. The lead is still good.")
		else:
			p.reputation = CareerRules.REP_FAILED
			p.lines.append("You got out without the data. The lead is still good.")
	elif job != null:
		if got_it:
			p.credits = CareerRules.job_pay(job, p.clean)
			p.karma = CareerRules.job_karma(job, p.clean)
			p.reputation = host.grade
			if job.id != &"" and not career.finished_jobs.has(job.id):
				career.finished_jobs.append(job.id)
			p.lines.append("Paid %d Credits%s." % [p.credits, " (clean run bonus)" if p.clean else ""])
		elif p_outcome == &"dumpshocked":
			p.reputation = CareerRules.REP_DUMPSHOCK
			p.lines.append("No pay. Word gets around that you got dumpshocked.")
		else:
			p.reputation = CareerRules.REP_FAILED
			p.lines.append("No pay. The client is not impressed.")
	# A clean win leaves your mark: your sigil floats at that gate from now on.
	if got_it or not run.deckers_beaten.is_empty():
		var m := NetMap.load_default()
		for gid in m.nodes_of_kind(&"gate"):
			if m.node(gid).get("host", &"") == host.id and career.add_item("trophies", String(gid)):
				p.lines.append("Your sigil now floats at %s's gate." % host.display_name)
	if Relics.has(career, "patchwork") and career.persona_damage > 0:
		career.persona_damage = maxi(0, career.persona_damage - Relics.PATCH)
		p.lines.append("Patchwork mends your persona.")
	# Security deckers: a finished trace burns you; beating one makes your name.
	if run.traced_by != "":
		var e := String(Lore.person(run.traced_by).get("entity", ""))
		Intel.add_heat(career, e, SecurityDeckers.TRACED_HEAT)
		Intel.message(career, String(Lore.person(run.traced_by).get("name", "")).get_slice(" (", 0), "I know your persona now. So does %s." % Lore.entity(e).get("name", "my company"))
		p.lines.append("%s traced you. %s's heat on you jumps." % [String(Lore.person(run.traced_by).name).get_slice(" (", 0), Lore.entity(e).get("name", "")])
	for who in run.deckers_beaten:
		p.reputation += SecurityDeckers.BEAT_REP
		p.karma += SecurityDeckers.BEAT_KARMA
		career.add_item("deckers_beaten", who)
		var nm := String(Lore.person(who).get("name", who)).get_slice(" (", 0)
		p.lines.append("You threw %s offline. Word gets around." % nm)
		Intel.message(career, nm, SecurityDeckers.taunt(who, "beaten"))
	p.lines.append_array(SaintStory.after_run(career, the_job, p_outcome, got_it))
	career.credits += p.credits
	career.karma += p.karma
	career.reputation = maxi(0, career.reputation + p.reputation)
	if p.karma > 0:
		p.lines.append("+%d karma." % p.karma)
	if p.reputation != 0:
		p.lines.append("Reputation %+d (now %d)." % [p.reputation, career.reputation])
	if career.body_damage > 0 or career.persona_damage > 0:
		p.lines.append("You carry %d body and %d persona damage. Heal on your server." % [career.body_damage, career.persona_damage])
	return p
