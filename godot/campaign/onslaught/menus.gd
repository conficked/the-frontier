extends CanvasLayer

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")
const Dialogue = preload("res://campaign/onslaught/dialogue.gd")
const UiKit = preload("res://campaign/onslaught/ui_kit.gd")
const ActorSprite = preload("res://campaign/onslaught/actor_sprite.gd")

const LINES := {
	"quartermaster": [
		"Bring me the hides off whatever walks out of the Woodland. I can't forge steel out of good intentions.",
		"Thornhide's pelt turns an axe edge. Funny what a dead thing teaches you about armour.",
		"Gorrak's tusks are on my bench now. Every blade you carry out of here has a bit of the Ford in it.",
		"The Moon-Eater's fang won't cool. I quench it every night and every night it's warm by morning.",
		"Root-Eye lens. Look through it and the whole forge looks underwater. Don't look through it.",
		"Velmorr's bones are good iron, if you can stop them twitching long enough to hammer.",
		"Halvard's oath-plate. I'll melt it down. He swore to hold the wall. Now he can, in pieces, on you.",
		"Asterion's horn kept its heat for a week. Your weapon will remember that forge-hall. Go finish it.",
		"There's nothing left out there worth killing. I'm forging the bell for the gate instead.",
	],
	"healer": [
		"Flasks are full. Drink between wounds, not after the third one. I've buried the ones who waited.",
		"You smell like the Woodland. Sit. Hearts back, flasks full. Now go before I start asking questions.",
		"Causeway water in your boots again. Flasks are full. Iren's rules: you drink, you live.",
		"The Dusk got into your eyes, I can see it. Full flasks. Blink twice for me. Good.",
		"Spores in your hair. Root Caverns, yes? Flasks are full. Burn those clothes. The road bends to the Fen and the sea before it ever reaches the Catacombs. My brother Aldric marched with Halvard. If he's down there, I'm the one who goes to him.",
		"The catacomb dead whisper to people who bleed down there. Don't bleed down there.",
		"Frostbite on three fingers. You'll keep them. Flasks are full. Halvard's men didn't keep theirs.",
		"Highland ash in every cut. I scrubbed it out. You're full. One more wild left.",
		"You came back. That's all any of us ever wanted to say about you. Sit by the fire a while.",
	],
	"scout": [
		"Woodland road's open. The fires are dead out there, though. Light one and I'll mark it on the map. My father scouted that road for the Watch. He marked every turn with a running hare.",
		"Ravine Causeway's next. Orcs ride the ford in lines. They say Gorrak keeps trophies from the Watch. If you see a longbow with a hare carved in it... I'd want to know.",
		"Dusk Ruins. Things fly there that shouldn't. The fire at the gatehouse will hold.",
		"There's a way down into Root Caverns past the Dusk. It breathes. You'll hear it.",
		"Catacombs under the roots. Velmorr keeps his court there. Don't let him count you.",
		"Frozen Ruins next. The old garrison never stopped standing watch. It just stopped being alive.",
		"Crystal Highlands, up above the snow. The forge-hall glows at night. Asterion's still working.",
		"Deepwood. Last fire on the map. Past it is the thing that woke all of this. Pyreheart.",
		"Every fire on the map is lit. I've stopped marking roads. I'm just drawing the trees now.",
	],
	"watch": [
		"I keep the roster. Pick who walks out that gate. Steel, bow, tome or prayer. And if you ever find a silver-fire brooch out there, bring it to me. The Watch wore them.",
		"One warden down. Change your hunter if you need to. Nobody here will think less of you.",
		"Two down. The roster's long because the graveyard's long. Pick wisely.",
		"The Moon-Eater's dead and I slept through a whole night. First time in years.",
		"The ford took a hundred names off my roll. If you find their marks on the coast road, remember where.",
		"Velmorr's gone quiet. The dead out by the wall stopped walking. The Frozen Ruins are next. That was Halvard's last post. Take me with you when you go.",
		"Halvard was my captain once. Don't tell me how it went. Just pick a hunter and keep walking.",
		"One wild left. Whatever you choose, choose what you're best with.",
		"Roster's closed. No more names. I'm going to sleep for a week.",
	],
	"woodcutter": [
		"Watch the goblin behind the raiders. When his arm goes up, double back. And the trees out there stopped growing three winters back. Wood just... waits.",
		"Causeway orcs throw their weight forward. Roll through them. My axe wants work. But somebody has to feed the Refuge fires while the nights are this long.",
		"Dusk flyers circle before they dive. Count the circle. Move on the third pass. If you ever give us a proper night again, I'll take it as a sign to come with you.",
		"Bone archers in the caverns. Get through the first rank before the second one draws.",
		"Catacomb bone-men come back if the necromancer lives. Kill the one in robes first.",
		"Frozen garrison holds shields up. Hit them from behind, or wait for the swing and riposte.",
		"Highland fire-things leave burning ground. Don't stand in the orange. I lost a boot learning that.",
		"Deepwood demons don't flinch. Whatever's hitting you, it won't stop. Neither can you.",
		"I cut a log for every warden you killed. Biggest fire this refuge ever had.",
	],
}
# Lines while the coast road (Fen, Quay, Keep) is the next wild; keyed by that region's id.
const COAST := {
	"scout": {
		"fen": "Follow the water east out of Root Caverns. The ferrymen hung two lamps at every crossing. If you see one burning alone, keep moving.",
		"quay": "The current runs from the ford to Saltwake Quay. I've seen what washes up there. Watch for the silver flame on the buckles.",
		"keep": "The winch at the quay feeds straight into Saltwake Keep. Follow the chain. There's a way down to the Catacombs under the toll hall.",
	},
	"healer": {
		"fen": "We never found Aldric at the ford. If the river carried him into the Fen, there might still be a sign of him.",
		"quay": "Fen water in every cut. Flasks are full. The Quay is next. The Catacombs can wait for me a little longer.",
		"keep": "An empty Watch coat on the chain? Aldric stitched his name inside the cuff. I'd know his hand anywhere.",
	},
	"woodcutter": {
		"fen": "Orcs in the reeds and dead men on the boards. Watch the riders. They'll drive you into the arrows.",
		"quay": "The bell sets their pace. Get behind the shields while the archers are drawing.",
		"keep": "They'll rush the stairs from both sides. Keep the lower hall clear or the archers will pin you there.",
	},
}

var world
var root: Control
var _preview: Node2D
var _class_pick := 0
var _detail: VBoxContainer
var _cursor: TextureRect
var _cursor_t := 0.0
var _sign: Control
# Where Back (Esc, pad B) leads from the open screen; empty on screens that only close from their own buttons.
var _back := Callable()


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS


# The ember cursor follows whichever button has focus, so mouse and pad both read as one selection.
func _process(delta: float) -> void:
	if root == null:
		return
	_cursor_t += delta
	if is_instance_valid(_sign):
		_sign.rotation = sin(_cursor_t * 0.9) * 0.012 + sin(_cursor_t * 2.3) * 0.003
	if _cursor == null:
		return
	var f = root.get_viewport().gui_get_focus_owner()
	if not (f is Button) or not f.is_visible_in_tree() or not root.is_ancestor_of(f):
		_cursor.visible = false
		return
	_cursor.visible = true
	var r: Rect2 = f.get_global_rect()
	var at := _cursor.texture as AtlasTexture
	if at != null:
		var fw: float = at.region.size.x
		var frames := int(at.atlas.get_width() / fw)
		at.region.position.x = fw * (int(_cursor_t * 8.0) % maxi(1, frames))
	var bob := sin(_cursor_t * 6.0) * 2.0
	_cursor.global_position = Vector2(r.position.x - _cursor.size.x - 2.0 + bob, r.get_center().y - _cursor.size.y * 0.5)


func is_open() -> bool:
	return root != null


func _unhandled_input(event: InputEvent) -> void:
	if root == null or not _back.is_valid() or not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	Ctx.audio.sfx("ui_confirm", -10.0, 0.8, 0.0)
	_back.call()


func _open(dim := 0.72) -> VBoxContainer:
	close(false)
	_back = Callable()
	root = Control.new()
	root.theme = UiKit.theme()
	UiKit.full_rect(root)
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.02, dim)
	UiKit.full_rect(shade)
	root.add_child(shade)
	var vig := UiKit.kit_tex("bg_vignette.png")
	if vig != null:
		var v := TextureRect.new()
		v.texture = vig
		v.stretch_mode = TextureRect.STRETCH_SCALE
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.full_rect(v)
		root.add_child(v)
	var center := CenterContainer.new()
	UiKit.full_rect(center)
	root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	_cursor = null
	var strip := UiKit.kit_tex("cursor_strip.png")
	if strip != null:
		var at := AtlasTexture.new()
		at.atlas = strip
		var fw := float(UiKit.kit_meta("cursor_strip.png").get("fw", strip.get_height() / 2)) * 2.0
		at.region = Rect2(0, 0, fw, strip.get_height())
		_cursor = TextureRect.new()
		_cursor.texture = at
		_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cursor.size = at.region.size
		_cursor.visible = false
		root.add_child(_cursor)
	world.get_tree().paused = true
	return box


func _nameplates(on: bool) -> void:
	if world.camp == null:
		return
	for v in world.camp.villagers:
		if is_instance_valid(v) and v.nameplate != null:
			v.nameplate.visible = on


func close(unpause := true) -> void:
	_nameplates(true)
	if root != null:
		root.queue_free()
		root = null
	_preview = null
	_sign = null
	if unpause and world.mode != "title":
		world.get_tree().paused = false


func _focus_first(box: Control) -> void:
	for c in box.find_children("*", "Button", true, false):
		if not c.disabled:
			c.grab_focus.call_deferred()
			return


func _wrap(text: String, size := 8, color := UiKit.DIM, width := 520.0) -> Label:
	var l := UiKit.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


func _leave() -> void:
	var tree := get_tree()
	close(false)
	Ctx.audio.stop_music(0.12)
	await tree.create_timer(0.24, true, false, true).timeout
	tree.create_timer(0.25, true, false, true).timeout.connect(tree.quit)
	world.queue_free()


func show_title() -> void:
	var box := _open(0.15)
	_nameplates(false)
	var panel := box.get_parent()
	var center := panel.get_parent()
	center.remove_child(panel)
	panel.queue_free()
	var keep := HBoxContainer.new()
	keep.add_theme_constant_override("separation", 44)
	center.add_child(keep)
	var mark := VBoxContainer.new()
	mark.alignment = BoxContainer.ALIGNMENT_CENTER
	mark.add_theme_constant_override("separation", 2)
	keep.add_child(mark)
	var crest := UiKit.kit_tex("logo_crest.png")
	if crest != null:
		var cr := TextureRect.new()
		cr.texture = crest
		cr.custom_minimum_size = Vector2(crest.get_width(), mini(crest.get_height(), 236))
		cr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.add_child(cr)
	var word := UiKit.title("The Frontier", 56, Color(0.96, 0.84, 0.58))
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_child(word)
	var started := bool(Ctx.save.data.started)
	var entries: Array = []
	if started:
		entries.append(["Continue", _continue])
	entries.append(["New Expedition", _new_expedition])
	if started:
		entries.append(["Prologue", func():
			close(false)
			world.play_prologue(show_title)])
	entries.append(["Settings", show_settings.bind(show_title)])
	entries.append(["Leave", _leave])
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 0)
	var board_tex := UiKit.kit_tex("signboard.png")
	if board_tex != null:
		keep.add_child(_signboard(board_tex, menu))
	else:
		var board := PanelContainer.new()
		board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		keep.add_child(board)
		board.add_child(menu)
	for e in entries:
		var b := UiKit.carved(e[0], e[1], true)
		if board_tex != null:
			b.add_theme_font_size_override("font_size", Ctx.assets.title_size(36))
		menu.add_child(b)
	if started:
		_ledger(root)
	_focus_first(menu)


# The title menu hangs on chains from the top of the screen; _process sways it about the chains' midpoint.
func _signboard(tex: Texture2D, menu: VBoxContainer) -> Control:
	var meta: Dictionary = UiKit.kit_meta("signboard.png")
	var holder := Control.new()
	holder.custom_minimum_size = tex.get_size()
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sign := Control.new()
	sign.size = tex.get_size()
	holder.add_child(sign)
	var rings: Array = meta.get("rings", [[20, 6], [156, 6]])
	sign.pivot_offset = Vector2((float(rings[0][0]) + float(rings[1][0])) * 1.0, -260.0)
	var link := UiKit.kit_tex("chain.png")
	if link == null:
		link = UiKit.kit_tex("rope.png")
	if link != null:
		for rg in rings:
			var c := TextureRect.new()
			c.texture = link
			c.stretch_mode = TextureRect.STRETCH_TILE
			c.size = Vector2(link.get_width(), 400)
			c.position = Vector2(float(rg[0]) * 2.0 - link.get_width() * 0.5, float(rg[1]) * 2.0 - 400.0)
			sign.add_child(c)
	var art := TextureRect.new()
	art.texture = tex
	sign.add_child(art)
	var tr: Array = meta.get("text_rect", [24, 22, 128, 106])
	menu.position = Vector2(float(tr[0]), float(tr[1])) * 2.0
	menu.size = Vector2(float(tr[2]), float(tr[3])) * 2.0
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	sign.add_child(menu)
	_sign = sign
	return holder


func _ledger(parent: Control) -> void:
	var s: Dictionary = Ctx.save.data.stats
	var note := UiKit.panel("Parchment")
	var note_tex := UiKit.kit_box("note.png")
	if note_tex != null:
		note.add_theme_stylebox_override("panel", note_tex)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	note.add_child(lines)
	lines.add_child(UiKit.ink("Ledger of the Watch", 8, UiKit.INK_RED))
	for row in [["Expeditions", str(int(s.expeditions))], ["Wardens slain", str(int(s.wardens))], ["Fallen", str(int(s.carts))], ["Deepest", Db.REGIONS[int(s.best_depth)].name]]:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var k := UiKit.ink(row[0], 8, UiKit.INK_DIM)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(k)
		hb.add_child(UiKit.ink(row[1], 8))
		lines.add_child(hb)
	note.custom_minimum_size = Vector2(240, 0)
	note.position = Vector2(700, 410)
	parent.add_child(note)
	var nail := UiKit.kit_tex("nail.png")
	if nail != null:
		var hole: Array = UiKit.kit_meta("note.png").get("nail_hole", [60, 6])
		var n := TextureRect.new()
		n.texture = nail
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.position = note.position + Vector2(float(hole[0]) * 2.0 * note.custom_minimum_size.x / 240.0, float(hole[1]) * 2.0) - nail.get_size() * 0.5
		parent.add_child(n)


func _continue() -> void:
	close(false)
	world.continue_game()
	world.get_tree().paused = false


func _new_expedition() -> void:
	close(false)
	world.play_prologue(func(): show_class_select(_begin_with, "Choose your hunter"))


func _begin_with(cid: String) -> void:
	close(false)
	world.start_new(cid)


func _quote(who: String, anchor: String) -> Label:
	return _wrap("%s: \"%s\"" % [who, line_for(anchor)], 8, Color(0.95, 0.85, 0.65), 560)


func show_class_select(on_pick: Callable, heading: String) -> void:
	var box := _open(0.82)
	var head := UiKit.header("The Muster Roll")
	head.tooltip_text = heading
	box.add_child(head)
	if world.mode != "title" and Ctx.save.data["class"] != "soldier":
		box.add_child(_quote("Harl", "watch"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var roll := UiKit.panel("Inset")
	row.add_child(roll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	roll.add_child(list)
	_class_pick = maxi(0, Db.CLASS_ORDER.find(String(Ctx.save.data["class"])))
	for i in Db.CLASS_ORDER.size():
		var cid: String = Db.CLASS_ORDER[i]
		var b := UiKit.carved(String(Db.CLASSES[cid].name), _pick_class.bind(cid, on_pick))
		b.custom_minimum_size = Vector2(176, 31)
		var crest := UiKit.kit_tex("crest_%s.png" % cid, 1)
		b.icon = crest if crest != null else Ctx.assets.icon(Db.CLASSES[cid].icon)
		b.expand_icon = false
		b.focus_entered.connect(_show_class.bind(cid))
		b.mouse_entered.connect(_show_class.bind(cid))
		list.add_child(b)
	var well := UiKit.panel("Inset")
	row.add_child(well)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(190, 232)
	stage.clip_contents = true
	well.add_child(stage)
	var watermark := TextureRect.new()
	watermark.name = "Watermark"
	watermark.position = Vector2(31, 4)
	watermark.size = Vector2(128, 128)
	watermark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	watermark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	watermark.modulate = Color(1, 1, 1, 0.22)
	stage.add_child(watermark)
	_preview = Node2D.new()
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.position = Vector2(95, 146)
	stage.add_child(_preview)
	var plate := UiKit.label("", 8, UiKit.GOLD)
	plate.name = "Plate"
	plate.position = Vector2(0, 214)
	plate.size = Vector2(190, 16)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(plate)
	var sheet := UiKit.panel("Parchment")
	row.add_child(sheet)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 1)
	_detail.custom_minimum_size = Vector2(320, 0)
	sheet.add_child(_detail)
	box.add_child(UiKit.carved("Back", close if world.mode != "title" else show_title, true))
	_back = close if world.mode != "title" else show_title
	list.get_child(_class_pick).grab_focus.call_deferred()
	_show_class(Db.CLASS_ORDER[_class_pick])


func _ink_wrap(text: String, color := UiKit.INK_DIM, width := 320.0) -> Label:
	var l := UiKit.ink(text, 8, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


func _show_class(cid: String) -> void:
	if _preview == null:
		return
	var c: Dictionary = Db.CLASSES[cid]
	for n in _preview.get_children():
		n.queue_free()
	var stage := _preview.get_parent()
	var crest := UiKit.kit_tex("crest_%s.png" % cid, 4)
	(stage.get_node("Watermark") as TextureRect).texture = crest
	for hero in Db.COMPANIONS.values():
		if hero["class"] == cid:
			(stage.get_node("Plate") as Label).text = String(hero.short).to_upper()
			break
	var spr := ActorSprite.new()
	_preview.add_child(spr)
	spr.setup(c.actor, 5.5)
	spr.set_outline(Color(world.color_of(cid), 0.7))
	var reel: Array = ["idle", "attack1", "move", "attack2", "idle", "attack3"].filter(func(n): return spr.has_anim(n))
	_preview_cycle(spr, reel, 1)
	for n in _detail.get_children():
		n.queue_free()
	_detail.add_child(UiKit.title(c.name, 28, UiKit.INK_RED))
	_detail.add_child(UiKit.ink(c.title, 8, UiKit.INK_DIM))
	var armor := int(Ctx.save.data.upgrades.armor)
	_detail.add_child(UiKit.ink("HEARTS %d  ·  SPEED %d  ·  %s" % [int(c.hearts) + armor / 2, int(c.speed), String(c.primary.kind).to_upper()], 8, UiKit.INK_DARK))
	_detail.add_child(_ink_wrap(c.blurb, UiKit.INK_DARK))
	var rule := ColorRect.new()
	rule.color = Color(UiKit.INK_DIM, 0.5)
	rule.custom_minimum_size = Vector2(0, 1)
	_detail.add_child(rule)
	var cleared: int = Ctx.save.story_count()
	var sp_open: bool = cleared >= int(Db.UNLOCKS.special)
	var rows := [
		["[J] ATTACK", "Hold to combo, three strikes." if c.primary.kind == "melee" else "Hold to fire; aims ahead.", true],
		["[K] %s%s" % [String(c.skill.name).to_upper(), "  ·  HOLD TO BLOCK" if c.skill.id == "aegis" else ""], c.skill.desc, true],
		["[I] %s" % String(c.special.name).to_upper(), c.special.desc if sp_open else Db.UNLOCK_TEXT.special, sp_open],
		["[L] %s" % String(Db.ARTS[cid].name).to_upper(), String(Db.ARTS[cid].desc), true],
	]
	for rw in rows:
		_detail.add_child(UiKit.ink(rw[0] + ("" if rw[2] else "  (SEALED)"), 8, UiKit.INK_RED if rw[2] else UiKit.INK_DIM))
		_detail.add_child(_ink_wrap(rw[1]))


func _preview_cycle(spr, reel: Array, i: int) -> void:
	if not is_instance_valid(spr) or not spr.is_inside_tree():
		return
	var anim: String = reel[i % reel.size()]
	spr.play(anim, true)
	var hold: float = 1.6 if anim == "idle" or anim == "move" else spr.anim_length(anim) + 0.25
	get_tree().create_timer(hold, true, false, true).timeout.connect(_preview_cycle.bind(spr, reel, i + 1))


func _pick_class(cid: String, on_pick: Callable) -> void:
	on_pick.call(cid)


func show_story(heading: String, body: String, controls := true) -> void:
	var box := _open(0.85)
	box.add_child(UiKit.header(heading))
	var page := UiKit.panel("Parchment")
	box.add_child(page)
	page.add_child(_ink_wrap(body, UiKit.INK_DARK, 560))
	if not controls:
		box.add_child(UiKit.carved("Continue", close, true))
		_focus_first(box)
		return
	box.add_child(_wrap(CONTROLS, 8, UiKit.DIM, 560))
	box.add_child(_wrap("Bank spoils at watch-fires. Visit Brannoc, the Refuge smith, inside the smithy. Odile keeps the Frontier Ledger in the Hall of Records.", 8, UiKit.GOLD, 560))
	box.add_child(_wrap("Only the small mark at your chest can be hit. It shows itself when bullets close in. Brush bullets past it to fill your Art meter. Kill 15 without being touched for a Bloodrush heart. Monsters drop hearts, and every wave you survive bleeds one more.", 8, Color(0.7, 0.95, 1.0), 560))
	box.add_child(UiKit.carved("Continue", close, true))
	_focus_first(box)


func show_settings(back: Callable) -> void:
	var box := _open(0.85)
	box.add_child(UiKit.header("Settings"))
	var st: Dictionary = Ctx.save.data.settings
	for key in ["music", "sfx", "shake"]:
		var row := HBoxContainer.new()
		row.add_child(UiKit.label(key.to_upper(), 12))
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(st[key])
		slider.custom_minimum_size = Vector2(260, 20)
		slider.value_changed.connect(_set_setting.bind(key))
		row.add_child(slider)
		box.add_child(row)
	box.add_child(UiKit.button("TOUCH CONTROLS", show_touch_settings.bind(back), 12))
	box.add_child(UiKit.button("TOGGLE FULLSCREEN", _toggle_fullscreen))
	box.add_child(UiKit.carved("Back", back, true))
	_back = back
	_focus_first(box)


func show_touch_settings(back: Callable) -> void:
	var box := _open(0.85)
	box.add_child(UiKit.header("Touch Controls"))
	box.add_child(UiKit.label("Raise the controls or resize the action buttons.", 8, UiKit.DIM))
	var st: Dictionary = Ctx.save.data.settings
	for spec in [["Button size", "touch_size", 85, 115, 5, "%"], ["Lift", "touch_lift", 0, 50, 10, " px"], ["Opacity", "touch_opacity", 40, 100, 10, "%"]]:
		var row := HBoxContainer.new()
		var name_label := UiKit.label(spec[0], 12)
		name_label.custom_minimum_size.x = 154
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var key: String = spec[1]
		var value := UiKit.label(str(int(st[key])) + spec[5], 12, UiKit.GOLD)
		value.custom_minimum_size.x = 90
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for direction in [-1, 1]:
			var adjust := UiKit.button("-" if direction < 0 else "+", func():
				st[key] = clampi(int(st[key]) + direction * spec[4], spec[2], spec[3])
				value.text = str(st[key]) + spec[5]
				Ctx.save.write()
			)
			adjust.custom_minimum_size = Vector2(56, 44)
			row.add_child(adjust)
			if direction < 0:
				row.add_child(value)
		box.add_child(row)
	box.add_child(UiKit.button("RESET TOUCH CONTROLS", func():
		st.touch_size = 100
		st.touch_lift = 0
		st.touch_opacity = 80
		Ctx.save.write()
		show_touch_settings(back)
	, 10))
	_back = show_settings.bind(back)
	box.add_child(UiKit.carved("Back", _back, true))
	_focus_first(box)


func _set_setting(v: float, key: String) -> void:
	Ctx.save.data.settings[key] = v
	Ctx.audio.music_volume = float(Ctx.save.data.settings.music)
	Ctx.audio.sfx_volume = float(Ctx.save.data.settings.sfx)
	Ctx.audio.refresh_volume()
	Ctx.save.write()


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)


func _forge_note(box: VBoxContainer, at_fire: bool) -> void:
	var ready: Array = world.forge_ready(at_fire)
	if ready.is_empty():
		return
	var where := " at the Refuge" if at_fire else ""
	var note := "Brannoc has %d upgrades to choose from%s." % [ready.size(), where]
	if ready.size() == 1:
		var key: String = ready[0]
		var level: int = Ctx.save.upgrade(key)
		var verb := "upgrade" if Db.FORGE.has(key) or level > 0 else "make"
		note = "Brannoc can %s %s%s." % [verb, Db.upgrade_short(key, Ctx.save.data["class"], level), where]
	box.add_child(_wrap(note, 8, UiKit.GOLD))


func show_depart() -> void:
	var box := _open()
	box.add_child(UiKit.header("Frontier Ledger"))
	var stats: Dictionary = Ctx.save.data.stats
	box.add_child(UiKit.label("ODILE   ·   %d expeditions   ·   %d wardens   ·   %d fallen" % [stats.expeditions, stats.wardens, stats.carts], 9, UiKit.GOLD))
	box.add_child(UiKit.label("Travel to a lit watch-fire", 8, UiKit.DIM))
	_forge_note(box, false)
	var roads := GridContainer.new()
	roads.columns = 2 if Ctx.save.data.fires.size() > 6 else 1
	roads.add_theme_constant_override("h_separation", 12)
	box.add_child(roads)
	for i in Db.ROUTE:
		if Ctx.save.fire_lit(i):
			var r: Dictionary = Db.REGIONS[i]
			var tag := "  · cleared" if Ctx.save.is_cleared(i) else ""
			var button := UiKit.button(String(r.name) + tag, _depart.bind(i), 9)
			button.custom_minimum_size = Vector2(248, 37)
			roads.add_child(button)
	box.add_child(UiKit.carved("Stay a While", close))
	_focus_first(box)


func _depart(i: int) -> void:
	close()
	world.transition(world.depart.bind(i))


func show_fire(i: int) -> void:
	var box := _open()
	box.add_child(UiKit.header("Watch-Fire"))
	box.add_child(UiKit.label(String(Db.REGIONS[i].name).to_upper(), 12, UiKit.GOLD))
	box.add_child(_wrap("Rest or return home to bank your spoils. Resting refills hearts and flasks, but the beasts return.", 8))
	box.add_child(UiKit.carved("Rest by the Fire", _rest.bind(i)))
	var manage := UiKit.carved("Manage War Band" if not world.in_combat() else "Manage War Band  (beasts too close)", show_band.bind(i))
	manage.disabled = world.in_combat() or not Ctx.save.fire_lit(i)
	box.add_child(manage)
	box.add_child(UiKit.carved("Return to the Refuge", _go_home))
	_forge_note(box, true)
	box.add_child(UiKit.carved("Keep Moving", close))
	_back = close
	_focus_first(box)


func _rest(i: int) -> void:
	close()
	world.rest_at_fire(i)


func _go_home() -> void:
	close()
	world.transition(world.enter_camp)


func line_for(anchor: String) -> String:
	var lines: Array = LINES.get(anchor, [])
	if lines.is_empty():
		return "Light the fires. Come back."
	var coast: Dictionary = COAST.get(anchor, {})
	var ahead: int = Ctx.save.next_wild()
	if ahead >= 0 and coast.has(String(Db.REGIONS[ahead].id)):
		return coast[String(Db.REGIONS[ahead].id)]
	return lines[mini(Ctx.save.story_count(), lines.size() - 1)]


func smith() -> void:
	if not Ctx.save.data.heard.has("refuge.blacksmith"):
		Ctx.save.data.heard["refuge.blacksmith"] = 1
		Ctx.save.write()
		world.hud.say("Brannoc", Db.forge_greeting(String(world.hunter.class_id)), UiKit.GOLD)
		return
	show_forge()


func speak(npc) -> void:
	var anchor: String = npc.identity.anchor
	Ctx.save.data.heard[anchor] = Ctx.save.story_count()
	Ctx.save.write()
	Ctx.audio.sfx("ui_confirm", -8.0)
	if npc.drilling:
		world.refuge.drill.train(anchor)
		return
	if anchor == "watch":
		show_roster()
	elif anchor == "healer":
		npc.tend_wounds()
		world.hunter.potions = world.hunter.max_potions
		world.hunter.hearts = world.hunter.max_hearts
		Ctx.audio.sfx("heal", -6.0)
		world.hud.clear_talk()
		world.hud.say("Iren", line_for(anchor), UiKit.GOLD)


func show_refuge_roll() -> void:
	var box := _open()
	box.add_child(UiKit.header("Refuge Roll"))
	var village = world.refuge
	var count := 0
	var next := ""
	for ri in Db.ROUTE:
		if ri >= village.RETURNS.size():
			continue
		if Ctx.save.is_cleared(ri):
			count += 1
		elif next == "":
			next = Db.REGIONS[ri].name
	box.add_child(UiKit.label("HOME AGAIN    %d / %d" % [count, village.RETURNS.size()], 12, UiKit.GOLD))
	for id in village.RETURNS:
		var ri: int = village.RETURNS.find(id)
		var person: Dictionary = village.PEOPLE[id]
		var home: bool = Ctx.save.is_cleared(ri)
		var row := HBoxContainer.new()
		var place := UiKit.label(Db.REGIONS[ri].name, 9, UiKit.DIM)
		place.custom_minimum_size.x = 200
		row.add_child(place)
		row.add_child(UiKit.label("%s  ·  %s" % [person.name, person.job] if home else "Road closed", 9, UiKit.GOLD if home else UiKit.DIM))
		box.add_child(row)
	box.add_child(_wrap("Defeat the warden of %s to bring another villager home." % next if next != "" else "Everyone on Odile's roll is home.", 8, UiKit.DIM, 430))
	box.add_child(UiKit.carved("Done", close, true))
	_back = close
	_focus_first(box)


func show_roster() -> void:
	var box := _open()
	box.add_child(UiKit.header("Watch Roster"))
	if Ctx.save.data["class"] != "soldier":
		box.add_child(_quote("Harl", "watch"))
	box.add_child(UiKit.button("THE WAR BAND", show_band))
	box.add_child(UiKit.button("CHANGE YOUR HUNTER", show_class_select.bind(_swap_class, "Watch Roster")))
	box.add_child(UiKit.button("LEAVE", close))
	_back = close
	_focus_first(box)


# Harl's roster in the Refuge (fire < 0) or the same roster at a lit watch-fire. Rows read active, reserve or locked.
func show_band(fire := -1, focus_id := "") -> void:
	var box := _open(0.85)
	box.add_theme_constant_override("separation", 3)
	var slots: int = world.band_capacity()
	var band: Array = world.band()
	box.add_child(UiKit.header("The War Band"))
	var intro := "Swap companions here. Wounds and fallen allies stay with your band." if fire >= 0 else "Wardens unlock allies. Larger bands draw more foes. Stand near fallen allies to revive."
	box.add_child(_wrap(intro, 8, UiKit.DIM, 600))
	box.add_child(UiKit.label(_band_outlook(band, slots), 8, UiKit.GOLD))
	var cid := String(Ctx.save.data["class"])
	var focus: Button = null
	for id in Db.band_order(cid):
		var c: Dictionary = Db.COMPANIONS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 28)
		var stage := Control.new()
		stage.custom_minimum_size = Vector2(56, 46)
		var holder := Node2D.new()
		holder.position = Vector2(28, 35)
		stage.add_child(holder)
		var spr := ActorSprite.new()
		holder.add_child(spr)
		spr.setup(c.actor, 2.0)
		spr.play("idle")
		var unlocked: bool = world.companion_unlocked(id)
		if not unlocked:
			spr.modulate = Color(0.15, 0.15, 0.2, 0.9)
		row.add_child(stage)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0)
		text.custom_minimum_size = Vector2(440, 0)
		var state := "LOCKED"
		if band.has(id):
			state = "ACTIVE"
		elif unlocked:
			state = "RESERVE"
		var hp: Array = world.companion_health(id)
		var heading := HBoxContainer.new()
		var title := UiKit.label("%s  ·  %s" % [String(c.name).to_upper(), String(c.role).to_upper()], 8, c.color if unlocked else UiKit.DIM)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(title)
		if unlocked and hp[0] < hp[1]:
			heading.add_child(UiKit.label("DOWN" if hp[0] <= 0 else "%d/%d HP" % [ceili(hp[0]), int(hp[1])], 8, Color(1.0, 0.55, 0.4)))
		heading.add_child(UiKit.label(state, 8, Color(0.57, 0.92, 0.69) if band.has(id) else (UiKit.GOLD if unlocked else UiKit.DIM)))
		text.add_child(heading)
		text.add_child(_wrap(c.blurb if unlocked else _join_hint(Db.join_beat(cid, id)), 8, UiKit.DIM, 440))
		row.add_child(text)
		var b: Button
		if not unlocked:
			b = UiKit.button("LOCKED", close, 8)
			b.disabled = true
		elif band.has(id):
			b = UiKit.button("DISMISS", _toggle_band.bind(id, fire), 8)
		elif band.size() < slots:
			b = UiKit.button("RECRUIT", _toggle_band.bind(id, fire), 8)
		else:
			b = UiKit.button("SWAP IN", _show_swap.bind(id, fire), 8)
		b.custom_minimum_size = Vector2(90, 0)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.set_meta("band_id", id)
		if id == focus_id and not b.disabled:
			focus = b
		row.add_child(b)
		box.add_child(row)
	box.add_child(UiKit.carved("Done", _band_back.bind(fire), true))
	_back = _band_back.bind(fire)
	if focus != null:
		focus.grab_focus.call_deferred()
	else:
		_focus_first(box)


func _band_back(fire: int) -> void:
	if fire >= 0:
		show_fire(fire)
	else:
		show_roster()


# Capacity, the next recruit and the next slot, so players know what the coming wardens bring.
func _band_outlook(band: Array, slots: int) -> String:
	var cid := String(Ctx.save.data["class"])
	var parts: Array = ["BAND %d/%d" % [band.size(), slots]]
	var next := Db.joins_after(cid, Ctx.save.story_count() + 1)
	if next != "":
		parts.append("NEXT RECRUIT %s once %s falls" % [String(Db.COMPANIONS[next].short).to_upper(), Db.warden_short(Db.join_beat(cid, next) - 1)])
	var slot_warden := Db.next_slot_warden(Ctx.save.data.cleared)
	if slot_warden != "":
		parts.append("NEXT SLOT once %s falls" % slot_warden)
	else:
		parts.append("ALL FOUR SLOTS OPEN")
	return "    ·    ".join(parts)


# Second step of a swap: the reserve member is chosen, now pick who steps back. Each choice previews the trade.
func _show_swap(in_id: String, fire: int) -> void:
	var box := _open(0.85)
	var c: Dictionary = Db.COMPANIONS[in_id]
	box.add_child(UiKit.header("Swap In %s" % String(c.short)))
	var hp: Array = world.companion_health(in_id)
	box.add_child(_wrap("%s joins with %d of %d health. Who steps back to the reserve? They keep their wounds and cooldowns until you rest." % [String(c.short), ceili(hp[0]), int(hp[1])], 8, UiKit.DIM, 520))
	for out_id in world.band():
		var o: Dictionary = Db.COMPANIONS[out_id]
		var oh: Array = world.companion_health(out_id)
		var b := UiKit.carved("%s steps back  ·  %s  ·  %d/%d HP" % [String(o.short), Db.companion_role(out_id), ceili(oh[0]), int(oh[1])], _swap.bind(in_id, out_id, fire))
		b.set_meta("band_id", out_id)
		box.add_child(b)
	box.add_child(UiKit.carved("Back", show_band.bind(fire, in_id), true))
	_back = show_band.bind(fire, in_id)
	_focus_first(box)


func _swap(in_id: String, out_id: String, fire: int) -> void:
	if world.swap_band(in_id, out_id):
		Ctx.audio.sfx("stamp", -6.0)
	else:
		Ctx.audio.sfx("ui_deny", -6.0)
	show_band(fire, in_id)


func _join_hint(beat: int) -> String:
	var warden: String = String(Db.APEX[Db.REGIONS[beat - 1].wardens[0]].name).get_slice(",", 0)
	return "Joins once %s falls." % warden


func _toggle_band(id: String, fire := -1) -> void:
	var ok: bool = world.dismiss(id) if world.band().has(id) else world.recruit(id)
	Ctx.audio.sfx("stamp" if ok else "ui_deny", -6.0)
	show_band(fire, id)


func _swap_class(cid: String) -> void:
	close()
	world.change_class(cid)


func show_forge() -> void:
	var box := _open(0.85)
	box.add_child(UiKit.header("Brannoc's Forge"))
	box.add_child(_quote("Brannoc", "quartermaster"))
	var ready: Array = world.forge_ready()
	var rows := VBoxContainer.new()
	box.add_child(rows)
	for key in Db.FORGE:
		_forge_row(rows, key, Db.FORGE[key], true)
	for key in Db.CHARMS:
		_forge_row(rows, key, Db.CHARMS[key], false)
	if ready.size() < Db.upgrade_keys().filter(func(key): return Ctx.save.upgrade(key) < Db.upgrade_max(key)).size():
		box.add_child(UiKit.label("Red counts are still short. Gear & Stores shows where each spoil drops.", 8, UiKit.DIM))
	box.add_child(UiKit.carved("Gear & Stores", show_inventory.bind(show_forge), true))
	box.add_child(UiKit.carved("The Relic Case  (%d found)" % Ctx.save.data.relics.size(), show_relics, true))
	box.add_child(UiKit.carved("Done", close, true))
	_back = close
	_focus_first(box)


func show_inventory(back: Callable) -> void:
	var box := _open(0.88)
	box.add_child(UiKit.header("Gear & Stores"))
	box.add_child(UiKit.label("EQUIPPED · Forged tiers carry over when you switch hunters.", 8, UiKit.DIM))
	for key in Db.FORGE:
		var rank: int = Ctx.save.upgrade(key)
		var item := Db.gear(key, world.hunter.class_id, rank)
		var row := HBoxContainer.new()
		row.add_child(UiKit.icon_rect(item.icon if rank else Db.FORGE[key].icon, 32))
		row.add_child(UiKit.label("%s   %d/8" % [item.name, rank], 8, UiKit.GOLD))
		row.add_child(UiKit.label("   " + item.stats, 8))
		box.add_child(row)
	box.add_child(UiKit.label("REFUGE STORES · Gold numbers show spoils lost if you retreat.", 8, UiKit.DIM))
	# Red x/N marks a spoil still short for one of Brannoc's next forgings, counting what you carry.
	var stock: Dictionary = Ctx.save.data.materials.duplicate()
	for k in world.loot:
		stock[k] = int(stock.get(k, 0)) + int(world.loot[k])
	var needs := Db.forge_needs(Ctx.save.data.upgrades, stock)
	var grid := GridContainer.new()
	grid.columns = 4
	box.add_child(grid)
	for r in Db.STORY_END + 1:
		grid.add_child(UiKit.label(Db.region(r).name, 8, UiKit.GOLD))
		for t in 3:
			var id := Db.material_id(r, t)
			var held := int(world.loot.get(id, 0))
			var cell := HBoxContainer.new()
			cell.custom_minimum_size.x = 186
			cell.add_child(UiKit.icon_rect(Db.material_icon(id), 24))
			if needs.has(id):
				cell.add_child(UiKit.label("%s  %d/%d" % [Db.material_name(id), Ctx.save.mat(id), int(needs[id])], 8, Color(1, 0.5, 0.45)))
			else:
				cell.add_child(UiKit.label("%s  %d" % [Db.material_name(id), Ctx.save.mat(id)], 8, UiKit.PARCH if Ctx.save.mat(id) else UiKit.DIM))
			if held:
				cell.add_child(UiKit.label("+%d" % held, 8, UiKit.GOLD))
			grid.add_child(cell)
	if not needs.is_empty():
		box.add_child(_wrap("Red x/N: short for Brannoc's next forging. Common spoils (first column) drop from any beast, rare ones from elites and wardens, trophies only from that region's warden.", 8, UiKit.DIM, 700))
	box.add_child(UiKit.carved("Back", back, true))
	_back = back
	_focus_first(box)


func show_relics() -> void:
	var box := _open(0.88)
	var camp: bool = world.mode == "camp"
	var on: Array = Ctx.save.data.relics_on
	var owned: Array = Ctx.save.data.relics
	var slots: int = Db.relic_slots(Ctx.save.story_count())
	box.add_child(UiKit.header("Relic Case"))
	box.add_child(_wrap("Wardens leave something of themselves behind; elites sometimes carry a trinket. Wear %d at once (more slots after the 3rd and 6th wardens). %s" % [slots, "Click a relic to wear or store it." if camp else "Relics can only be changed at the Refuge."], 8, UiKit.DIM, 640))
	var detail := _wrap("", 8, Color(0.95, 0.9, 0.8), 640)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	for id in Db.RELIC_ORDER:
		var def: Dictionary = Db.RELICS[id]
		var have: bool = owned.has(id)
		var b := UiKit.button(String(def.name) if have else "? ? ?", _toggle_relic.bind(id), 8)
		b.custom_minimum_size = Vector2(158, 30)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var tex: Texture2D = world.hud.relic_tex(id)
		if have and tex != null:
			b.icon = tex
		if on.has(id):
			b.text = "◆ " + b.text
			b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
		b.disabled = not have or not camp or (not on.has(id) and on.size() >= slots)
		var hint: String
		if have:
			hint = "%s · %s%s" % [String(def.name).to_upper(), def.desc, "  (WORN)" if on.has(id) else ""]
		elif def.from == "elite":
			hint = "Unknown. Elites sometimes carry this."
		else:
			hint = "Unknown. Left behind by %s." % Db.APEX[def.from].name
		b.focus_entered.connect(func(): detail.text = hint)
		b.mouse_entered.connect(func(): detail.text = hint)
		grid.add_child(b)
	box.add_child(grid)
	box.add_child(detail)
	box.add_child(UiKit.carved("Done", close, true))
	_back = close
	_focus_first(box)


func show_bestiary() -> void:
	var box := _open(0.9)
	var book: Dictionary = Ctx.save.data.bestiary
	var seen := 0
	var ids: Array = Db.MONSTERS.keys() + Db.APEX.keys()
	for id in ids:
		if int(book.get(id, 0)) > 0:
			seen += 1
	box.add_child(UiKit.header("Bestiary"))
	box.add_child(_wrap("Everything the wilds have sent at the Refuge, and how many you've put down. %d of %d known." % [seen, ids.size()], 8, UiKit.DIM, 640))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	for id in ids:
		var n: int = int(book.get(id, 0))
		var def: Dictionary = Db.APEX[id] if Db.APEX.has(id) else Db.MONSTERS[id]
		var warden: bool = Db.APEX.has(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.custom_minimum_size = Vector2(0, 44)
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(40, 40)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.texture = Dialogue.portrait(String(def.actor))
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if n <= 0:
			pic.modulate = Color(0, 0, 0, 0.85)
		row.add_child(pic)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0)
		text.custom_minimum_size = Vector2(580, 0)
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var head := ("%s%s  ·  slain %d" % ["WARDEN  " if warden else "", String(def.name).to_upper(), n]) if n > 0 else "? ? ?"
		text.add_child(UiKit.label(head, 8, (Color(1.0, 0.55, 0.4) if warden else UiKit.GOLD) if n > 0 else UiKit.DIM))
		text.add_child(_wrap(String(Db.LORE.get(id, "")) if n > 0 else "Not yet met.", 8, UiKit.DIM, 580))
		row.add_child(text)
		list.add_child(row)
	box.add_child(scroll)
	box.add_child(UiKit.carved("Done", close, true))
	_back = close
	_focus_first(box)


func _toggle_relic(id: String) -> void:
	var on: Array = Ctx.save.data.relics_on
	if on.has(id):
		on.erase(id)
	elif on.size() < Db.relic_slots(Ctx.save.story_count()):
		on.append(id)
	Ctx.save.write()
	world.hunter.refresh_relics()
	Ctx.audio.sfx("stamp", -4.0)
	show_relics()


func _forge_row(rows: VBoxContainer, key: String, def: Dictionary, track: bool) -> void:
	var level: int = Ctx.save.upgrade(key)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var preview := Db.gear(key, world.hunter.class_id, mini(level + 1, def.max)) if track else {}
	row.add_child(UiKit.icon_rect(preview.icon if track else def.icon, 32))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.custom_minimum_size = Vector2(470, 0)
	var open: bool = level < int(def.max)
	var eligible: bool = open and Ctx.save.can_afford(Db.upgrade_cost(key, level + 1))
	# Eligible rows glow and lead with a diamond so the eye finds them before the rest.
	var mark := "◆ " if eligible else ""
	var title_col: Color = Color(1.0, 0.96, 0.7) if eligible else UiKit.GOLD
	if track:
		var current := Db.gear(key, world.hunter.class_id, level)
		var target := "  >  " + String(preview.name).to_upper() if open else ""
		text.add_child(UiKit.label("%s%s  %d/%d%s" % [mark, String(current.name).to_upper(), level, def.max, target], 8, title_col))
		var stats := String(preview.stats) if not open else "After forging · " + Db.gear_delta(key, world.hunter.class_id, level)
		text.add_child(UiKit.label(stats, 8, Color(0.75, 1.0, 0.7) if eligible else UiKit.DIM))
	else:
		var target2 := "  >  %d/%d" % [level + 1, int(def.max)] if open else ""
		text.add_child(UiKit.label("%s%s  %d/%d%s" % [mark, String(def.name).to_upper(), level, int(def.max), target2], 8, title_col))
		text.add_child(_wrap(def.desc, 8, UiKit.DIM, 470))
	var b: Button
	if level < int(def.max):
		var cost: Dictionary = Db.forge_cost(key, level + 1) if track else Db.charm_cost(key, level + 1)
		var recipe := HBoxContainer.new()
		text.add_child(recipe)
		for id in cost:
			var have: int = Ctx.save.mat(id)
			recipe.add_child(UiKit.icon_rect(Db.material_icon(id), 16))
			recipe.add_child(UiKit.label("%s %d/%d" % [Db.material_name(id), have, cost[id]], 8, Color(0.6, 1.0, 0.6) if have >= cost[id] else Color(1, 0.5, 0.45)))
		b = UiKit.button("FORGE", _buy.bind(key, cost), 8)
		b.disabled = not Ctx.save.can_afford(cost)
	else:
		b = UiKit.button("MAXED", close, 8)
		b.disabled = true
	b.custom_minimum_size = Vector2(76, 0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	row.add_child(b)
	rows.add_child(row)


func _buy(key: String, cost: Dictionary) -> void:
	Ctx.save.spend(cost)
	Ctx.save.data.upgrades[key] = Ctx.save.upgrade(key) + 1
	Ctx.save.write()
	Ctx.audio.sfx("stamp", -2.0)
	var cid: String = world.hunter.class_id
	world.change_class(cid)
	show_forge()


const CONTROLS := "MOVE A/D (stick) · JUMP Space/W (A) · CLIMB W/S or arrows (stick) · DROP S+Space (down+A) · ROLL Q/Shift (B), untouchable · ATTACK J/F/LMB (X), hold · SKILL K/RMB (LB) · SPECIAL I/U/Mouse4 (RB) · ART L/MMB (Y) · FLASK H (D-pad down) · INTERACT E (D-pad up) · PAUSE Esc (Start)"


func show_codex() -> void:
	var box := _open(0.88)
	var h = world.hunter
	var c: Dictionary = h.cdef
	var cleared: int = Ctx.save.data.cleared.size()
	box.add_child(UiKit.header("Hunter's Codex"))
	box.add_child(UiKit.label("%s · %s" % [String(c.name).to_upper(), String(c.title).to_upper()], 8, world.class_color()))
	var rows := [
		["[J] ATTACK", "Hold to keep striking." if c.primary.kind == "melee" else "Hold to keep firing. Aims at whatever is ahead of you.", true],
		["[K] SKILL · " + String(c.skill.name).to_upper(), c.skill.desc, true],
		["[I] SPECIAL · " + String(c.special.name).to_upper(), c.special.desc, h.special_unlocked],
		["[L] ART · " + String(Db.ARTS[h.class_id].name).to_upper(), String(Db.ARTS[h.class_id].desc) + " Fill the meter by grazing bullets and landing hits.", true],
		["[Q] ROLL", "Untouchable while rolling. Roll through a bullet for a PERFECT dodge and slow time.", true],
		["[H] FLASK", "Heals two hearts. Watch-fires and the Refuge refill them.", true],
		["BLOODRUSH", "Every 15 kills without being hit restores a heart. Melee kills count double.", true],
		["AWAKENED ART", "Art hits half again as hard and heals a heart.", h.awakened],
		["MASTERY", "Skill and Special recover 25% faster.", h.cd_mult < 1.0],
	]
	var unlock_keys := {2: "special", 7: "awakened", 8: "mastery"}
	for i in rows.size():
		var row: Array = rows[i]
		var open: bool = row[2]
		box.add_child(UiKit.label(row[0] + ("" if open else "  (LOCKED)"), 8, UiKit.GOLD if open else UiKit.DIM))
		box.add_child(_wrap(row[1] if open else Db.UNLOCK_TEXT[unlock_keys[i]], 8, UiKit.DIM if open else Color(0.6, 0.5, 0.45), 600))
	box.add_child(_wrap("Wilds cleared: %d of %d" % [cleared, Db.REGIONS.size()], 8, Color(0.8, 1.0, 0.8), 600))
	box.add_child(UiKit.carved("Back", show_pause, true))
	_back = show_pause
	_focus_first(box)


func show_pause() -> void:
	var box := _open()
	box.add_child(UiKit.header("Paused"))
	box.add_child(UiKit.carved("Resume the Hunt", close))
	if world.mode == "field":
		var lost: int = world.unbanked_count()
		box.add_child(UiKit.carved("Fall Back to the Refuge" + ("  (lose %d spoils)" % lost if lost > 0 else ""), _abandon))
	box.add_child(UiKit.carved("Gear & Stores", show_inventory.bind(show_pause)))
	box.add_child(UiKit.carved("Hunter's Codex", show_codex))
	box.add_child(UiKit.carved("Relic Case", show_relics))
	box.add_child(UiKit.carved("Bestiary", show_bestiary))
	box.add_child(UiKit.carved("Settings", show_settings.bind(show_pause)))
	box.add_child(UiKit.carved("Return to the Title", _to_title))
	# Esc, pad B and the touch back button resume, like Resume the Hunt.
	_back = close
	_focus_first(box)


func _abandon() -> void:
	world.loot.clear()
	close()
	world.transition(world.enter_camp)


func _to_title() -> void:
	Ctx.save.write()
	world.get_tree().paused = false
	world.get_tree().reload_current_scene()


func show_finale() -> void:
	Ctx.save.data.finale_seen = true
	Ctx.save.write()
	var s: Dictionary = Ctx.save.data.stats
	show_story("The Frontier Sleeps", "Pyreheart burns out in the heart of Deepwood. The wilds lie down, and the wardens' fires go cold one by one, all the way back to the Refuge.\n\nThe watch on the walls sees the dawn come up quiet for the first time anyone can remember.\n\nExpeditions %d · Fallen %d · Monsters slain %d\n\nThe frontier will wake again. The fires stay lit for whoever walks out next." % [int(s.expeditions), int(s.carts), int(s.kills)], false)
