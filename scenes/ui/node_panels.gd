class_name NodePanels
extends RefCounted
## Builds the right window for a public node. Each panel is a NodePanel
## subclass below; Main shows it and listens for `closed` and `changed`.

const PROGRAMS := {
	&"probe": "Probe · analyze hosts", &"spoof": "Spoof · log on, deceive IC, hide", &"breach": "Breach · decrypt",
	&"siphon": "Siphon · locate and download", &"spike": "Spike · attack IC",
	&"blink": "Blink · teleport forward", &"overclock": "Overclock · faster running",
	&"gravity": "Gravity Hack · higher jumps, slow fall", &"wallwalker": "Wallwalker · endless wall runs",
	&"tether": "Tether · zip to anchors", &"railrider": "Rail Rider · faster highways",
}


static func make(kind: StringName, node: Dictionary, career: Career) -> NodePanel:
	var p: NodePanel
	match kind:
		&"safehouse": p = SafeHousePanel.new()
		&"jobs": p = JobKioskPanel.new()
		&"market": p = MarketPanel.new()
		&"broker": p = BrokerPanel.new()
		&"info": p = InfoPanel.new()
		&"chat": p = ChatPanel.new()
		&"intel": p = IntelPanel.new()
		&"bazaar": p = BazaarPanel.new()
		&"shrine": p = ShrinePanel.new()
		&"arena": p = ArenaPanel.new()
		&"casino": p = CasinoPanel.new()
		&"arcade": p = ArcadePanel.new()
		&"home": p = HomePanel.new()
		_: return null
	p.set_meta("node", node.get("id", &""))
	p.setup(String(node.get("label", "")), career)
	return p
