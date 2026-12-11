extends RefCounted

# Hunter classes use the Zerie human sheets. Primary kinds: melee (combo rects) or ranged (shots).
const CLASSES := {
	"knight": {"name": "Knight", "title": "Shield of the Watch", "actor": "m_knight", "hearts": 5, "speed": 235.0,
		"primary": {"kind": "melee", "damage": [20.0, 26.0, 38.0], "reach": [Vector2(60, 56), Vector2(66, 60), Vector2(84, 70)]},
		"special": {"id": "shield_bash", "name": "Shield Bash", "desc": "Charge behind your shield. Smash bullets aside and hurl monsters back.", "cd": 7.0},
		"skill": {"id": "aegis", "name": "Aegis", "desc": "Hold to raise the shield. Bullets that strike its face are destroyed and feed your Art."},
		"blurb": "Sword-and-board. Every swing cuts bullets out of the air. Hold Aegis to swallow a barrage head-on.", "icon": "shield"},
	"soldier": {"name": "Soldier", "title": "Pike of the Road Watch", "actor": "m_soldier", "hearts": 5, "speed": 240.0,
		"primary": {"kind": "melee", "damage": [17.0, 21.0, 34.0], "reach": [Vector2(104, 30), Vector2(104, 30), Vector2(120, 44)]},
		"special": {"id": "war_cry", "name": "War Cry", "desc": "A roar that hurls every nearby beast back, scatters close bullets and makes your strikes hit 40% harder for 5 seconds.", "cd": 12.0},
		"skill": {"id": "javelins", "name": "Javelin Volley", "desc": "Hurl three piercing javelins that shatter light bullets in their path.", "cd": 4.5},
		"blurb": "Long, narrow thrusts keep the horde at the length of a pike. Javelins punch through lines.", "icon": "helm"},
	"swordsman": {"name": "Swordsman", "title": "The Red Wind", "actor": "m_swordsman", "hearts": 5, "speed": 275.0,
		"primary": {"kind": "melee", "damage": [15.0, 17.0, 30.0], "reach": [Vector2(64, 54), Vector2(70, 58), Vector2(90, 66)]},
		"special": {"id": "whirlwind", "name": "Whirlwind", "desc": "Spin for a second as a storm of steel, cutting everything and every bullet around you.", "cd": 9.0},
		"skill": {"id": "flash_step", "name": "Flash Step", "desc": "Blink forward untouchable, cutting every bullet and monster along the line.", "cd": 3.2},
		"blurb": "Fastest blade on the frontier. Fragile, but Flash Step goes straight through a wall of shot.", "icon": "sword"},
	"armored_axeman": {"name": "Axeman", "title": "Woodcutter of the Refuge", "actor": "m_armored_axeman", "hearts": 6, "speed": 210.0,
		"primary": {"kind": "melee", "damage": [30.0, 36.0, 56.0], "reach": [Vector2(74, 70), Vector2(80, 72), Vector2(100, 84)]},
		"special": {"id": "bloodlust", "name": "Bloodlust", "desc": "For 6 seconds you hit 50% harder and every kill feeds Bloodrush twice over.", "cd": 16.0},
		"skill": {"id": "earthbreaker", "name": "Earthbreaker", "desc": "Slam the ground. A shockwave crushes nearby monsters and erases bullets around you.", "cd": 6.0},
		"blurb": "Slow, heavy and hard to kill. Each blow ends a monster; each slam clears the air.", "icon": "tree"},
	"archer": {"name": "Archer", "title": "Scout of the West Gate", "actor": "m_archer", "hearts": 4, "speed": 250.0,
		"primary": {"kind": "ranged", "shot": "arrow", "damage": 9.0, "rate": 0.2, "speed": 820.0, "pierce": 1, "spread": 0.0},
		"special": {"id": "piercing_shot", "name": "Piercing Shot", "desc": "One heavy arrow that runs through every monster and bullet in a line.", "cd": 6.0},
		"skill": {"id": "arrow_rain", "name": "Arrow Rain", "desc": "Loose a volley skyward. It falls across the ground ahead for two seconds.", "cd": 5.0},
		"blurb": "A steady stream of piercing arrows. Keep your distance and never stop moving.", "icon": "bow"},
	"wizard": {"name": "Wizard", "title": "Keeper of the Last Lamp", "actor": "m_wizard", "hearts": 3, "speed": 235.0,
		"primary": {"kind": "ranged", "shot": "fire", "damage": 12.0, "rate": 0.28, "speed": 560.0, "pierce": 0, "homing": 3.0, "spread": 0.12},
		"special": {"id": "blink", "name": "Blink", "desc": "Vanish and reappear a short way ahead, untouchable, leaving a burst of fire where you stood.", "cd": 5.0},
		"skill": {"id": "cinder_nova", "name": "Cinder Nova", "desc": "A ring of fire bursts outward, burning bullets and monsters alike.", "cd": 5.5},
		"blurb": "Seeking fire that finds its mark. Three hearts: one mistake in three is fatal.", "icon": "orb"},
	"priest": {"name": "Priest", "title": "Healer of the Infirmary", "actor": "m_priest", "hearts": 4, "speed": 225.0,
		"primary": {"kind": "ranged", "shot": "big", "damage": 19.0, "rate": 0.42, "speed": 380.0, "pierce": 2, "homing": 1.2, "spread": 0.0, "cancels": true},
		"special": {"id": "smite", "name": "Smite", "desc": "Call a pillar of light down on the nearest monster. Your companions are mended by its glow.", "cd": 10.0},
		"skill": {"id": "sanctuary", "name": "Sanctuary", "desc": "Raise a dome for three seconds. Bullets that enter it are unmade.", "cd": 11.0},
		"blurb": "Slow holy orbs that erase light bullets as they travel. Sanctuary buys breath in the worst storms.", "icon": "tome"},
}
const UNLOCKS := {"special": 1, "awakened": 4, "mastery": 6}
const UNLOCK_TEXT := {
	"special": "SPECIAL unlocks when Thornhide falls.",
	"awakened": "AWAKENED ART (half again the damage, and it heals a heart) after four wardens.",
	"mastery": "MASTERY (skill and special recover 25% faster) after six wardens.",
}
const ARTS := {
	"knight": {"name": "Unbroken Line", "desc": "Brace behind the shield: for a breath nothing gets past it, heavy shot included. Then a Breaker Charge smashes through everything ahead, harder for every bullet you held."},
	"soldier": {"name": "Rain of Pikes", "desc": "Two dozen javelins fall across the screen, piercing lines of monsters and shattering every light bullet they pass."},
	"swordsman": {"name": "Thousand Cuts", "desc": "Untouchable, your afterimage flashes between up to eight enemies, cutting each one, then the air itself is cleared."},
	"armored_axeman": {"name": "Fall of the Oak", "desc": "A slam that shakes the wild: beasts on the ground are launched and stunned, wardens reel, every bullet is gone."},
	"archer": {"name": "Starfall Volley", "desc": "Three volleys of seeking arrows rain onto every enemy in view; elites take the brunt."},
	"wizard": {"name": "Cinder Nova", "desc": "Every bullet on screen turns to a homing ember and flies back at the monsters that fired it."},
	"priest": {"name": "Silver Flame", "desc": "Holy fire burns all in view. You and the band are healed in full, the fallen rise, and the unmade bullets leave hearts behind."},
}


const CLASS_ORDER := ["knight", "soldier", "swordsman", "armored_axeman", "archer", "wizard", "priest"]

# What each creature throws is what it would carry: archers loose arrows, goblins pitch stones, chieftains hurl
# axes, the dead throw their own bones. Fighters with a blade close in and swing ("melee", dodged by stepping
# back). Only casters, eyes, wraiths and fiends fill the air with magic (orb, rice, big, star, fire).
# Thrown kinds: rock, boulder, axe, bone, spear, spore, glob, blood, lava, ice, arrow_*, cannonball.
const MONSTERS := {
	"slime": {"actor": "m_slime", "name": "Bog Slime", "hp": 26, "speed": 85, "arch": "hopper",
		"atk": [], "death": {"p": "splash", "n": 4, "spd": 220, "kind": "glob"}},
	"mushroom": {"actor": "m_lm_mushroom", "name": "Sporecap", "hp": 34, "speed": 50, "arch": "spore",
		"atk": [{"p": "aimed", "n": 3, "spread": 40, "spd": 95, "cd": 2.4, "kind": "spore"}], "death": {"p": "ring", "n": 8, "spd": 70, "kind": "spore"}},
	"goblin": {"actor": "m_lm_goblin", "name": "Thicket Goblin", "hp": 20, "speed": 175, "arch": "skirmisher",
		"atk": [{"p": "lob", "n": 1, "spd": 330, "cd": 1.7, "kind": "rock"}]},
	"orc": {"actor": "m_orc", "name": "Orc Raider", "hp": 44, "speed": 115, "arch": "brute",
		"atk": [{"p": "melee", "reach": 40, "cd": 1.6, "windup": 0.5}]},
	"armored_orc": {"actor": "m_armored_orc", "name": "Ironhide Orc", "hp": 420, "speed": 90, "arch": "brute", "scale": 4, "guard_front": true,
		"atk": [{"p": "melee", "reach": 56, "cd": 1.8, "windup": 0.6},
				{"p": "lob", "n": 3, "spread": 160, "spd": 300, "cd": 3.0, "kind": "boulder", "grav": 820, "lift": 30}]},

	"bat": {"actor": "m_bat", "name": "Rift Bat", "hp": 14, "speed": 230, "arch": "flyer",
		"atk": []},
	"flying_eye": {"actor": "m_lm_flying_eye", "name": "Gloam Eye", "hp": 36, "speed": 95, "arch": "hover",
		"atk": [{"p": "spiral", "arms": 3, "dur": 1.4, "rate": 0.09, "spd": 150, "turn": 140, "cd": 3.2, "kind": "rice"}]},
	"elite_orc": {"actor": "m_elite_orc", "name": "Orc Chieftain", "hp": 620, "speed": 105, "arch": "brute", "scale": 4,
		"atk": [{"p": "melee", "reach": 60, "cd": 1.7, "windup": 0.6},
				{"p": "lob", "n": 3, "spread": 120, "spd": 380, "cd": 2.6, "kind": "axe", "repeat": 2, "time": 1.6, "grav": 760}]},
	"orc_rider": {"actor": "m_orc_rider", "name": "Boar Rider", "hp": 70, "speed": 150, "arch": "charger",
		"atk": [{"p": "trail", "cd": 3.0, "kind": ""}]},

	"blood_monster_b": {"actor": "m_blood_monster_b", "name": "Blood Wisp", "hp": 24, "speed": 170, "arch": "flyer",
		"atk": [{"p": "aimed", "n": 2, "spread": 20, "spd": 200, "cd": 1.9, "kind": "blood"}]},
	"blood_monster_a": {"actor": "m_blood_monster_a", "name": "Clotted Horror", "hp": 60, "speed": 80, "arch": "spore",
		"atk": [{"p": "lob", "n": 3, "spread": 140, "spd": 280, "cd": 2.5, "kind": "blood", "grav": 700}], "death": {"p": "splash", "n": 8, "spd": 260, "kind": "blood"}},
	"blood_alpha": {"actor": "m_blood_monster_a", "name": "Clot Matriarch", "hp": 760, "speed": 70, "arch": "hover", "scale": 5,
		"atk": [{"p": "spiral", "arms": 5, "dur": 2.4, "rate": 0.08, "spd": 140, "turn": 90, "cd": 3.6, "kind": "blood"},
				{"p": "summon", "what": "blood_monster_b", "n": 3, "cd": 7.0}]},

	"soldier": {"actor": "m_soldier", "name": "Frost Levy", "hp": 32, "speed": 120, "arch": "skirmisher",
		"atk": [{"p": "aimed", "n": 1, "spd": 330, "cd": 1.8, "kind": "arrow_soldier"}]},
	"archer": {"actor": "m_archer", "name": "Rimewood Archer", "hp": 30, "speed": 100, "arch": "archer",
		"atk": [{"p": "line", "n": 3, "gap": 0.1, "spd": 430, "cd": 2.2, "kind": "arrow_elf"}]},
	"swordsman": {"actor": "m_swordsman", "name": "Oath-Breaker", "hp": 50, "speed": 165, "arch": "brute",
		"atk": [{"p": "melee", "reach": 44, "cd": 1.2, "windup": 0.4}]},
	"lancer": {"actor": "m_lancer", "name": "Ice Lancer", "hp": 72, "speed": 150, "arch": "charger",
		"atk": [{"p": "trail", "cd": 3.0, "kind": ""}, {"p": "aimed", "n": 1, "spd": 340, "cd": 3.2, "kind": "spear"}]},
	"armored_axeman": {"actor": "m_armored_axeman", "name": "Glacier Axeman", "hp": 95, "speed": 85, "arch": "brute",
		"atk": [{"p": "melee", "reach": 52, "cd": 1.7, "windup": 0.6}, {"p": "lob", "n": 1, "spd": 360, "cd": 3.0, "kind": "axe", "grav": 760}]},
	"priest": {"actor": "m_priest", "name": "Hollow Chaplain", "hp": 40, "speed": 70, "arch": "healer",
		"atk": [{"p": "ring", "n": 12, "spd": 95, "cd": 3.0, "kind": "star"}]},
	"knight": {"actor": "m_knight", "name": "Winter Knight", "hp": 900, "speed": 105, "arch": "brute", "scale": 4, "guard_front": true,
		"atk": [{"p": "melee", "reach": 62, "cd": 1.6, "windup": 0.6},
				{"p": "cross", "n": 4, "dur": 2.0, "rate": 0.1, "spd": 210, "turn": 60, "cd": 3.4, "kind": "ice"},
				{"p": "aimed", "n": 7, "spread": 70, "spd": 240, "cd": 2.2, "kind": "ice"}]},

	"wizard": {"actor": "m_warlock", "name": "Drowned Magus", "hp": 36, "speed": 90, "arch": "hover",
		"atk": [{"p": "stopgo", "n": 10, "spd": 200, "cd": 3.0, "kind": "star"}]},
	"ghostfire": {"actor": "m_ghostfire", "name": "Ghostfire", "hp": 40, "speed": 140, "arch": "flyer",
		"atk": [{"p": "beam", "w": 18, "len": 700, "warn": 0.7, "dur": 0.45, "cd": 3.6}]},
	"ghost_alpha": {"actor": "m_ghostfire", "name": "Bell Wraith", "hp": 980, "speed": 120, "arch": "hover", "scale": 5,
		"atk": [{"p": "beam_fan", "n": 5, "spread": 100, "w": 22, "len": 900, "warn": 0.8, "dur": 0.6, "cd": 4.0},
				{"p": "stopgo", "n": 20, "spd": 230, "cd": 3.0, "kind": "star"}]},

	"skeleton": {"actor": "m_skeleton", "name": "Crypt Guard", "hp": 34, "speed": 105, "arch": "brute",
		"atk": [{"p": "melee", "reach": 40, "cd": 1.4, "windup": 0.45}]},
	"skeleton_archer": {"actor": "m_skeleton_archer", "name": "Bone Archer", "hp": 28, "speed": 90, "arch": "archer",
		"atk": [{"p": "line", "n": 4, "gap": 0.08, "spd": 460, "cd": 2.3, "kind": "arrow_bone"}]},
	"armored_skeleton": {"actor": "m_armored_skeleton", "name": "Barrow Sentinel", "hp": 90, "speed": 80, "arch": "brute", "guard_front": true,
		"atk": [{"p": "melee", "reach": 48, "cd": 1.7, "windup": 0.55}]},
	"lm_skeleton": {"actor": "m_lm_skeleton", "name": "Gravewarden", "hp": 58, "speed": 95, "arch": "skirmisher",
		"atk": [{"p": "lob", "n": 2, "spread": 60, "spd": 320, "cd": 2.0, "kind": "bone"}]},
	"bone_white": {"actor": "m_bone_white", "name": "Ossuary Thrall", "hp": 22, "speed": 140, "arch": "chaser",
		"atk": []},
	"bone_yellow": {"actor": "m_bone_yellow", "name": "Gilded Thrall", "hp": 30, "speed": 150, "arch": "chaser",
		"atk": [], "death": {"p": "splash", "n": 5, "spd": 260, "kind": "bone"}},
	"greatsword_skeleton": {"actor": "m_greatsword_skeleton", "name": "Grave Champion", "hp": 1150, "speed": 115, "arch": "brute", "scale": 4,
		"atk": [{"p": "melee", "reach": 70, "cd": 1.6, "windup": 0.65},
				{"p": "splash", "n": 9, "spd": 340, "cd": 2.6, "kind": "bone"},
				{"p": "summon", "what": "bone_white", "n": 4, "cd": 6.0}]},

	"lava_slime": {"actor": "m_lava_slime", "name": "Magma Slime", "hp": 44, "speed": 80, "arch": "hopper",
		"atk": [{"p": "splash", "n": 5, "spd": 260, "cd": 2.4, "kind": "lava"}], "death": {"p": "splash", "n": 8, "spd": 300, "kind": "lava"}},
	"hellbat": {"actor": "m_hellbat", "name": "Cinder Bat", "hp": 24, "speed": 250, "arch": "flyer",
		"atk": [{"p": "aimed", "n": 1, "spd": 280, "cd": 1.6, "kind": "fire"}]},
	"hellhound": {"actor": "m_hellhound", "name": "Hellhound", "hp": 62, "speed": 190, "arch": "charger",
		"atk": [{"p": "trail", "cd": 2.6, "kind": "fire"}]},
	"demon_a": {"actor": "m_demon_a", "name": "Imp", "hp": 34, "speed": 160, "arch": "skirmisher",
		"atk": [{"p": "aimed", "n": 3, "spread": 30, "spd": 250, "cd": 1.8, "kind": "fire"}]},
	"ghost_hunter": {"actor": "m_ghostfire", "name": "Pyre Wraith", "hp": 1300, "speed": 130, "arch": "hover", "scale": 5,
		"atk": [{"p": "beam_spin", "n": 3, "w": 20, "len": 800, "warn": 0.9, "dur": 2.2, "turn": 50, "cd": 5.0},
				{"p": "spiral", "arms": 4, "dur": 2.0, "rate": 0.07, "spd": 170, "turn": -120, "cd": 3.2, "kind": "fire"}]},

	"black_knight_a": {"actor": "m_black_knight_a", "name": "Ash Knight", "hp": 85, "speed": 110, "arch": "brute",
		"atk": [{"p": "melee", "reach": 50, "cd": 1.5, "windup": 0.5}]},
	"black_knight_b": {"actor": "m_black_knight_b", "name": "Cannoneer", "hp": 100, "speed": 70, "arch": "bomber", "guard_front": true,
		"atk": [{"p": "mine", "n": 2, "ring": 14, "spd": 160, "cd": 2.8, "kind": "cannonball"}]},
	"warlock": {"actor": "m_warlock", "name": "Slag Warlock", "hp": 70, "speed": 85, "arch": "hover",
		"atk": [{"p": "spiral", "arms": 6, "dur": 1.8, "rate": 0.11, "spd": 140, "turn": 70, "cd": 3.0, "kind": "star"},
				{"p": "summon", "what": "demon_b", "n": 1, "cd": 9.0}]},
	"demon_b": {"actor": "m_demon_b", "name": "Hellfletcher", "hp": 40, "speed": 120, "arch": "archer",
		"atk": [{"p": "line", "n": 3, "gap": 0.1, "spd": 470, "cd": 2.0, "kind": "arrow_demon"}]},
	"black_knight_c": {"actor": "m_black_knight_c", "name": "Obsidian Paladin", "hp": 1700, "speed": 100, "arch": "brute", "scale": 4,
		"atk": [{"p": "melee", "reach": 66, "cd": 1.7, "windup": 0.6},
				{"p": "beam_fan", "n": 3, "spread": 50, "w": 26, "len": 1000, "warn": 0.75, "dur": 0.6, "cd": 3.4},
				{"p": "flower", "rings": 3, "n": 16, "spd": 120, "cd": 3.4, "kind": "big"}]},

	"demon_c": {"actor": "m_demon_c", "name": "Gorehorn", "hp": 70, "speed": 165, "arch": "charger",
		"atk": [{"p": "trail", "cd": 2.4, "kind": ""}]},
	"demon_e": {"actor": "m_demon_e", "name": "Scythe Fiend", "hp": 90, "speed": 140, "arch": "brute",
		"atk": [{"p": "melee", "reach": 64, "cd": 1.5, "windup": 0.5}, {"p": "wave_ring", "n": 14, "spd": 170, "cd": 3.4, "kind": "rice"}]},
	"demoness_b": {"actor": "m_demoness_b", "name": "Siren of Cinders", "hp": 60, "speed": 110, "arch": "hover",
		"atk": [{"p": "stopgo", "n": 14, "spd": 240, "cd": 2.6, "kind": "star"}]},
	"demoness_a": {"actor": "m_demoness_a", "name": "The Ashen Bride", "hp": 2300, "speed": 130, "arch": "hover", "scale": 4,
		"atk": [{"p": "spiral", "arms": 7, "dur": 2.4, "rate": 0.07, "spd": 160, "turn": 110, "cd": 3.4, "kind": "star"},
				{"p": "beam_fan", "n": 4, "spread": 90, "w": 22, "len": 1000, "warn": 0.7, "dur": 0.5, "cd": 3.6},
				{"p": "summon", "what": "demon_a", "n": 2, "cd": 8.0}]},
}

const ARCH := {
	"hopper": {"radius": 0.42},
	"spore": {"radius": 0.42},
	"skirmisher": {"radius": 0.38, "range": 280.0},
	"brute": {"radius": 0.42},
	"flyer": {"radius": 0.38},
	"hover": {"radius": 0.4, "range": 330.0},
	"charger": {"radius": 0.42},
	"archer": {"radius": 0.38, "range": 420.0},
	"healer": {"radius": 0.4, "range": 360.0},
	"bomber": {"radius": 0.42, "range": 380.0},
	"chaser": {"radius": 0.38},
}

# The world walks east from Castle Refuge. "lock" is the hunting ground (world x) where the onslaught
# and its wardens hold the hunter; "fire" is the watch-fire at the region's western edge.
const REGIONS := [
	{"id": "woodland", "name": "Frontier Woodland", "epithet": "The first ridge past the walls", "music": "woodland",
		"span": Vector2(0, 1280), "lock": Vector2(160, 1120), "fire": Vector2(48, 318), "waves": 3,
		"color": Color(0.55, 1.0, 0.55), "bullets": [Color(0.5, 1.0, 0.45), Color(1.0, 0.9, 0.45)],
		"commons": ["slime", "mushroom", "goblin", "orc", "bat"], "elites": ["armored_orc"], "wardens": ["wyrd_apex"],
		"materials": ["Thornsap", "Ironhide Plate", "Thornhide Pelt"],
		"intro": "Every night the frontier wakes and walks on the Refuge walls. The woodland goes first."},
	{"id": "causeway", "name": "Ravine Causeway", "epithet": "The bridges the orcs keep", "music": "causeway",
		"span": Vector2(1280, 2304), "lock": Vector2(1320, 2280), "fire": Vector2(1300, 240), "waves": 3,
		"color": Color(1.0, 0.68, 0.3), "bullets": [Color(1.0, 0.62, 0.25), Color(1.0, 0.92, 0.55)],
		"commons": ["goblin", "orc", "orc_rider", "flying_eye", "bat"], "elites": ["elite_orc"], "wardens": ["river_apex"],
		"materials": ["Reedfang", "Chieftain Tusk", "Ford-Reaver Tusk"],
		"intro": "The orc clans took the causeway the night the watch went dark. They charge anything that crosses."},
	{"id": "dusk", "name": "Dusk Ruins", "epithet": "Where the sun never quite sets", "music": "dusk",
		"span": Vector2(2304, 3584), "lock": Vector2(2470, 3430), "fire": Vector2(2324, 216), "waves": 3,
		"color": Color(0.85, 0.55, 1.0), "bullets": [Color(0.8, 0.5, 1.0), Color(1.0, 0.6, 0.75)],
		"commons": ["bat", "flying_eye", "blood_monster_b", "blood_monster_a"], "elites": ["blood_alpha"], "wardens": ["moon_apex"],
		"materials": ["Gloam Ichor", "Clot Heart", "Moon-Eater Fang"],
		"intro": "The ruins hold the last of the light. Something in them has been eating it."},
	{"id": "caverns", "name": "Root Caverns", "epithet": "Under the roots, an eye", "music": "caverns", "zoom": 1.15,
		"span": Vector2(3584, 4608), "lock": Vector2(3840, 4480), "fire": Vector2(3640, 252), "waves": 3,
		"color": Color(0.35, 1.0, 0.85), "bullets": [Color(0.3, 1.0, 0.8), Color(0.7, 0.85, 1.0)],
		"commons": ["wizard", "blood_monster_a", "slime", "ghostfire", "mushroom"], "elites": ["ghost_alpha"], "wardens": ["drowned_apex"],
		"materials": ["Root Bronze", "Wraith Lantern", "Root-Eye Lens"],
		"intro": "The caverns run under the whole frontier. Whatever watches from them has never blinked."},
	{"id": "catacombs", "name": "Sunken Catacombs", "epithet": "Every bone remembers", "music": "catacombs",
		"span": Vector2(4608, 5504), "lock": Vector2(4736, 5376), "fire": Vector2(4784, 295), "waves": 3,
		"color": Color(0.95, 0.88, 0.7), "bullets": [Color(0.95, 0.85, 0.6), Color(0.7, 1.0, 0.6)],
		"commons": ["skeleton", "skeleton_archer", "armored_skeleton", "lm_skeleton", "bone_white", "bone_yellow"],
		"elites": ["greatsword_skeleton"], "wardens": ["ossuary_apex"],
		"materials": ["Grave Dust", "Champion's Hilt", "Bone King's Crown"],
		"intro": "The old garrison buried its dead beneath the ruins. A necromancer has been waking them by name."},
	{"id": "frozen", "name": "Frozen Ruins", "epithet": "The garrison that kept its oath", "music": "frozen",
		"span": Vector2(5504, 6976), "lock": Vector2(6336, 6912), "fire": Vector2(5656, 293), "waves": 3, "frostbound": true,
		"color": Color(0.7, 0.92, 1.0), "bullets": [Color(0.65, 0.9, 1.0), Color(1.0, 1.0, 1.0)],
		"commons": ["soldier", "archer", "swordsman", "lancer", "armored_axeman", "priest"], "elites": ["knight"], "wardens": ["winter_apex"],
		"materials": ["Rime Steel", "Winter Crest", "Frozen Oath"],
		"intro": "The winter garrison still stands its posts: frozen, sworn, and turned against the living."},
	{"id": "highlands", "name": "Crystal Highlands", "epithet": "The forge above the clouds", "music": "highlands",
		"span": Vector2(6976, 8512), "lock": Vector2(7200, 8160), "fire": Vector2(7200, 383), "waves": 3,
		"color": Color(1.0, 0.45, 0.2), "bullets": [Color(1.0, 0.4, 0.2), Color(1.0, 0.85, 0.4)],
		"commons": ["black_knight_a", "black_knight_b", "warlock", "demon_b"], "elites": ["black_knight_c"], "wardens": ["pyro_apex"],
		"materials": ["Slagglass", "Obsidian Rivet", "Forge-Horn"],
		"intro": "Black knights hammer weapons for the deep on the crystal ledges. A bull minds the forge."},
	{"id": "deepwood", "name": "Deepwood", "epithet": "The burning heart", "music": "deepwood",
		"span": Vector2(8512, 9728), "lock": Vector2(8736, 9480), "fire": Vector2(8752, 257), "waves": 4,
		"color": Color(1.0, 0.25, 0.35), "bullets": [Color(1.0, 0.25, 0.3), Color(1.0, 0.75, 0.3)],
		"commons": ["lava_slime", "hellbat", "hellhound", "demon_a", "demon_b", "demon_c", "demon_e", "demoness_b"],
		"elites": ["ghost_hunter", "demoness_a"], "wardens": ["underfire_apex", "hell_apex"],
		"materials": ["Pyre Ember", "Ashen Veil", "Pyreheart Core"],
		"intro": "Deepwood burns without smoke. At its heart is the thing that wakes the frontier every night."},
]

# Apex monsters: one per region. Each phase lists spells cycled in order.
const APEX := {
	"wyrd_apex": {"actor": "m_werebear", "name": "Thornhide, the First-Woken", "hp": 1150, "scale": 7, "speed": 120,
		"phases": [
			{"name": "Bramble Roar", "spells": [
				{"p": "flower", "rings": 2, "n": 16, "spd": 120, "kind": "big", "time": 2.2},
				{"p": "charge", "speed": 900, "trail": "orb", "time": 1.6},
				{"p": "aimed", "n": 7, "spread": 60, "spd": 190, "kind": "rice", "repeat": 2, "time": 2.2}]},
			{"name": "Rootstorm", "spells": [
				{"p": "spiral", "arms": 3, "dur": 3.0, "rate": 0.09, "spd": 145, "turn": 110, "kind": "rice", "time": 3.4},
				{"p": "charge", "speed": 1000, "trail": "orb", "time": 1.6},
				{"p": "rain", "n": 22, "spd": 145, "kind": "orb", "time": 2.6}]},
			{"name": "Feral Bloom", "spells": [
				{"p": "spiral", "arms": 3, "dur": 3.2, "rate": 0.1, "spd": 130, "turn": -130, "kind": "rice", "time": 3.8, "also": {"p": "ring", "n": 8, "spd": 95, "kind": "big", "every": 2.0}},
				{"p": "charge", "speed": 1000, "trail": "orb", "count": 2, "time": 2.8}]},
		]},
	"river_apex": {"actor": "m_orc_rider", "name": "Gorrak, the Ford-Reaver", "hp": 2100, "scale": 6, "speed": 150,
		"phases": [
			{"name": "Riverbreak", "spells": [
				{"p": "charge", "speed": 900, "count": 2, "aim": 0.9, "daze": 2.6, "impact": "rocks", "time": 2.4},
				{"p": "aimed", "n": 3, "spread": 22, "spd": 320, "repeat": 2, "kind": "spear", "time": 2.0}]},
			{"name": "Undertow", "spells": [
				{"p": "lob", "n": 5, "spread": 300, "spd": 300, "repeat": 2, "kind": "rock", "time": 2.4},
				{"p": "charge", "speed": 950, "count": 2, "aim": 0.8, "daze": 2.2, "impact": "rocks", "time": 3.0}]},
			{"name": "Flood Tide", "spells": [
				{"p": "rain", "n": 34, "spd": 110, "grav": 260, "kind": "rock", "time": 3.0, "also": {"p": "aimed", "n": 2, "spread": 14, "spd": 320, "kind": "spear", "every": 1.4}},
				{"p": "charge", "speed": 1000, "count": 3, "aim": 0.7, "daze": 1.8, "impact": "rocks", "time": 3.6}]},
		]},
	"moon_apex": {"actor": "m_werewolf", "name": "The Moon-Eater", "hp": 2200, "scale": 7, "speed": 170,
		"phases": [
			{"name": "Lunar Hunger", "spells": [
				{"p": "stopgo", "n": 24, "spd": 260, "kind": "star", "repeat": 2, "time": 2.6},
				{"p": "charge", "speed": 1100, "trail": "orb", "count": 2, "time": 2.4}]},
			{"name": "Eclipse", "spells": [
				{"p": "cross", "n": 6, "dur": 3.0, "rate": 0.07, "spd": 190, "turn": 70, "kind": "rice", "time": 3.2},
				{"p": "flower", "rings": 5, "n": 18, "spd": 120, "kind": "star", "time": 2.6}]},
			{"name": "Devoured Moon", "spells": [
				{"p": "petal", "n": 36, "spd": 150, "kind": "orb", "repeat": 5, "time": 3.4},
				{"p": "charge", "speed": 1300, "trail": "star", "count": 4, "time": 3.6},
				{"p": "stopgo", "n": 40, "spd": 300, "kind": "star", "time": 2.4}]},
		]},
	"winter_apex": {"actor": "m_knight_templar", "name": "Sir Halvard, the Frozen Oath", "hp": 2600, "scale": 7, "speed": 120, "guard_front": true,
		"phases": [
			{"name": "Oath of the Wall", "spells": [
				{"p": "wall", "kind": "rice", "repeat": 3, "time": 2.4},
				{"p": "aimed", "n": 13, "spread": 100, "spd": 240, "kind": "rice", "repeat": 3, "time": 2.2}]},
			{"name": "Hail of Lances", "spells": [
				{"p": "rain", "n": 80, "spd": 220, "kind": "rice", "time": 3.0},
				{"p": "beam_fan", "n": 5, "spread": 120, "w": 22, "len": 1100, "warn": 0.8, "dur": 0.6, "time": 2.0},
				{"p": "summon", "what": "soldier", "n": 3, "time": 1.0}]},
			{"name": "Last Watch", "spells": [
				{"p": "cross", "n": 8, "dur": 3.2, "rate": 0.06, "spd": 200, "turn": -60, "kind": "rice", "time": 3.4, "also": {"p": "aimed", "n": 3, "spread": 12, "spd": 320, "kind": "big", "every": 0.6}},
				{"p": "charge", "speed": 1200, "trail": "rice", "count": 3, "time": 3.0}]},
		]},
	"drowned_apex": {"actor": "m_eyeball_monster", "name": "The Root-Eye", "hp": 2900, "scale": 9, "speed": 90,
		"phases": [
			{"name": "Toll", "spells": [
				{"p": "beam_spin", "n": 4, "w": 22, "len": 1200, "warn": 1.0, "dur": 3.0, "turn": 40, "time": 4.2},
				{"p": "petal", "n": 30, "spd": 140, "kind": "orb", "repeat": 4, "time": 2.8}]},
			{"name": "Undersong", "spells": [
				{"p": "stopgo", "n": 32, "spd": 260, "kind": "star", "repeat": 2, "time": 2.6},
				{"p": "beam_fan", "n": 7, "spread": 160, "w": 20, "len": 1200, "warn": 0.8, "dur": 0.6, "time": 2.2},
				{"p": "summon", "what": "wizard", "n": 2, "time": 1.0}]},
			{"name": "Requiem", "spells": [
				{"p": "beam_spin", "n": 6, "w": 20, "len": 1200, "warn": 1.0, "dur": 3.6, "turn": -55, "time": 4.6, "also": {"p": "ring", "n": 16, "spd": 120, "kind": "orb", "every": 1.0}},
				{"p": "spiral", "arms": 8, "dur": 3.0, "rate": 0.06, "spd": 150, "turn": 60, "kind": "star", "time": 3.2}]},
		]},
	"ossuary_apex": {"actor": "m_necromancer", "name": "Velmorr, the Bone King", "hp": 3400, "scale": 5, "speed": 110,
		"phases": [
			{"name": "Grave Census", "spells": [
				{"p": "summon", "what": "bone_white", "n": 6, "time": 1.2},
				{"p": "spiral", "arms": 5, "dur": 3.0, "rate": 0.07, "spd": 160, "turn": 90, "kind": "rice", "time": 3.2},
				{"p": "line", "n": 12, "gap": 0.05, "spd": 420, "kind": "big", "repeat": 2, "time": 1.8}]},
			{"name": "Ossuary Choir", "spells": [
				{"p": "wave_ring", "n": 32, "spd": 150, "kind": "rice", "repeat": 4, "time": 3.0},
				{"p": "summon", "what": "skeleton_archer", "n": 3, "time": 1.0},
				{"p": "stopgo", "n": 30, "spd": 280, "kind": "star", "time": 2.0}]},
			{"name": "Dust to Dust", "spells": [
				{"p": "cross", "n": 6, "dur": 3.6, "rate": 0.05, "spd": 170, "turn": 100, "kind": "rice", "time": 3.8, "also": {"p": "summon", "what": "bone_yellow", "n": 2, "every": 1.6}},
				{"p": "petal", "n": 40, "spd": 150, "kind": "orb", "repeat": 5, "time": 3.4}]},
		]},
	"underfire_apex": {"actor": "m_flame_golem", "name": "The Cinder Golem", "hp": 3800, "scale": 5, "speed": 95,
		"phases": [
			{"name": "Slag Flow", "spells": [
				{"p": "mine", "n": 5, "ring": 16, "spd": 170, "kind": "cannonball", "repeat": 2, "time": 2.6},
				{"p": "flower", "rings": 4, "n": 22, "spd": 130, "kind": "fire", "time": 2.4}]},
			{"name": "Eruption", "spells": [
				{"p": "rain", "n": 90, "spd": 230, "kind": "fire", "time": 3.2},
				{"p": "charge", "speed": 900, "trail": "fire", "count": 2, "time": 2.4},
				{"p": "spiral", "arms": 6, "dur": 2.8, "rate": 0.06, "spd": 170, "turn": -100, "kind": "fire", "time": 3.0}]},
			{"name": "Core Breach", "spells": [
				{"p": "spiral", "arms": 8, "dur": 4.0, "rate": 0.05, "spd": 160, "turn": 75, "kind": "fire", "time": 4.2, "also": {"p": "mine", "n": 2, "ring": 12, "spd": 160, "kind": "cannonball", "every": 1.4}},
				{"p": "beam_spin", "n": 3, "w": 24, "len": 1200, "warn": 1.0, "dur": 3.0, "turn": 60, "time": 4.2}]},
		]},
	"pyro_apex": {"actor": "m_minotaur", "name": "Asterion of the Forge", "hp": 4200, "scale": 7, "speed": 140,
		"phases": [
			{"name": "Anvil Stomp", "spells": [
				{"p": "charge", "speed": 1150, "trail": "big", "count": 3, "time": 3.0},
				{"p": "flower", "rings": 5, "n": 24, "spd": 140, "kind": "fire", "time": 2.6}]},
			{"name": "Labyrinth", "spells": [
				{"p": "wall", "kind": "rice", "repeat": 4, "time": 2.8},
				{"p": "cross", "n": 4, "dur": 3.0, "rate": 0.05, "spd": 220, "turn": 50, "kind": "big", "time": 3.2}]},
			{"name": "Molten Rampage", "spells": [
				{"p": "charge", "speed": 1350, "trail": "fire", "count": 5, "time": 4.4, "also": {"p": "ring", "n": 18, "spd": 140, "kind": "fire", "every": 0.8}},
				{"p": "petal", "n": 48, "spd": 160, "kind": "fire", "repeat": 5, "time": 3.4},
				{"p": "summon", "what": "black_knight_a", "n": 2, "time": 1.0}]},
		]},
	"hell_apex": {"actor": "m_demon_d", "name": "Pyreheart, the Wake Itself", "hp": 5200, "scale": 6, "speed": 120, "final": true,
		"phases": [
			{"name": "First Ember", "spells": [
				{"p": "spiral", "arms": 6, "dur": 3.0, "rate": 0.05, "spd": 170, "turn": 120, "kind": "fire", "time": 3.2},
				{"p": "beam_fan", "n": 6, "spread": 140, "w": 22, "len": 1200, "warn": 0.7, "dur": 0.6, "time": 2.0},
				{"p": "charge", "speed": 1200, "trail": "fire", "count": 2, "time": 2.4}]},
			{"name": "All the Wakes", "spells": [
				{"p": "stopgo", "n": 40, "spd": 300, "kind": "star", "repeat": 2, "time": 2.8},
				{"p": "rain", "n": 100, "spd": 240, "kind": "rice", "time": 3.2},
				{"p": "summon", "what": "demon_c", "n": 2, "time": 1.0}]},
			{"name": "Heartfire", "spells": [
				{"p": "beam_spin", "n": 5, "w": 22, "len": 1300, "warn": 1.0, "dur": 3.4, "turn": -55, "time": 4.6, "also": {"p": "aimed", "n": 5, "spread": 24, "spd": 280, "kind": "big", "every": 0.7}},
				{"p": "petal", "n": 56, "spd": 165, "kind": "fire", "repeat": 6, "time": 3.6}]},
			{"name": "The Wake Unending", "spells": [
				{"p": "cross", "n": 8, "dur": 4.5, "rate": 0.045, "spd": 180, "turn": 85, "kind": "fire", "time": 4.6, "also": {"p": "ring", "n": 20, "spd": 120, "kind": "star", "every": 0.9}},
				{"p": "charge", "speed": 1450, "trail": "fire", "count": 6, "time": 4.6},
				{"p": "flower", "rings": 6, "n": 26, "spd": 145, "kind": "big", "time": 3.0}]},
		]},
}

# Forge: each track's level N (1-based) costs materials from region N-1.
const FORGE := {
	"weapon": {"name": "Weapon Rank", "icon": "sword", "max": 8,
		"desc": "+14% damage per rank. Each rank is forged from the apex of the matching region.",
		"cost": [[0, 8], [1, 2], [2, 1]]},
	"armor": {"name": "Hunter's Mail", "icon": "helm", "max": 8,
		"desc": "Ranks 2, 4, 6 and 8 add a heart. Every rank lengthens mercy frames after a hit.",
		"cost": [[0, 10], [1, 3]]},
}
const CHARMS := {
	"flask": {"name": "Flask Belt", "icon": "potion", "max": 2, "desc": "+1 potion carried per hunt.",
		"cost": [[[1, 1, 2], [2, 0, 12]], [[4, 1, 3], [5, 0, 14]]]},
	"graze": {"name": "Grazing Charm", "icon": "feather", "max": 3, "desc": "+30% Art meter from grazing bullets.",
		"cost": [[[0, 0, 15], [1, 0, 15]], [[3, 0, 18], [3, 1, 2]], [[6, 0, 20], [6, 1, 2]]]},
	"step": {"name": "Featherstep", "icon": "boots", "max": 3, "desc": "-15% dodge cooldown and +10% move speed.",
		"cost": [[[2, 0, 15], [2, 1, 1]], [[4, 0, 18], [4, 1, 2]], [[7, 0, 20], [7, 1, 2]]]},
	"seal": {"name": "Hunter's Seal", "icon": "star", "max": 2, "desc": "+60% Hunter's Art damage and +0.5s Art invulnerability.",
		"cost": [[[3, 1, 2], [5, 1, 2]], [[6, 2, 1], [7, 0, 20]]]},
}

static func region(i: int) -> Dictionary:
	return REGIONS[i]


static func region_index(id: String) -> int:
	for i in REGIONS.size():
		if REGIONS[i].id == id:
			return i
	return 0


static func material_id(region_i: int, tier: int) -> String:
	return "%s:%d" % [REGIONS[region_i].id, tier]


static func material_name(mat_id: String) -> String:
	var parts := mat_id.split(":")
	var r: int = region_index(parts[0])
	return REGIONS[r].materials[int(parts[1])]


static func forge_cost(track: String, level: int) -> Dictionary:
	# level is the rank being bought (1-based).
	var out := {}
	var region_i: int = clampi(level - 1, 0, REGIONS.size() - 1)
	for pair in FORGE[track].cost:
		var tier: int = pair[0]
		var n: int = pair[1]
		if track == "weapon" and tier == 0:
			n += level * 2
		if track == "armor" and tier == 0:
			n += level * 2
		out[material_id(region_i, tier)] = n
	return out


static func charm_cost(charm: String, level: int) -> Dictionary:
	var out := {}
	for triple in CHARMS[charm].cost[level - 1]:
		out[material_id(triple[0], triple[1])] = triple[2]
	return out


# Relics: each warden drops its own the first time it dies; elites sometimes carry a minor one.
const LORE := {
	"slime": "Bog water that learned to hold a grudge. It splits the light as it hops.",
	"mushroom": "Sporecaps root where the Watch fell. Their breath is the color of old fires.",
	"goblin": "Thicket goblins strip the dead and dance in their boots. Quick, cowardly, many.",
	"orc": "Raiders who came down the ridge the winter the fires died. Hit like falling timber.",
	"armored_orc": "Ironhide plate is hammered from Watch shields. You can still see the silver flame.",
	"bat": "Rift bats nest in the cracks Pyreheart's heat left in the sky.",
	"flying_eye": "A Gloam Eye blinks once for every hunter it has watched die.",
	"elite_orc": "Chieftains wear their kills as a cloak. The heavier the cloak, the more they follow.",
	"orc_rider": "Boar riders hold the ford in lines, the way Gorrak taught them.",
	"blood_monster_b": "A wisp of something's last breath, still looking for the body.",
	"blood_monster_a": "Clots gather where the Dusk Ruins bled. They hum like a heartbeat.",
	"blood_alpha": "The Matriarch remembers every drop. She wants them back.",
	"soldier": "Frost Levies were the garrison's conscripts. Halvard's oath keeps them at post.",
	"archer": "Rimewood archers loose from the walls they died on. Their arrows don't miss twice.",
	"swordsman": "Oath-Breakers deserted the frozen wall once. Pyreheart sent them back.",
	"lancer": "Ice lancers still charge at the bugle that stopped sounding three winters ago.",
	"armored_axeman": "Glacier axemen split the ice so the dead could march through it.",
	"priest": "Hollow Chaplains bless the frozen. Kill them first, or the rest stand back up.",
	"knight": "Winter Knights were Halvard's lieutenants. They kneel to no one but him.",
	"wizard": "Drowned magi went into the caverns to read the roots. The roots read them.",
	"ghostfire": "Ghostfire is what's left when a watch-fire goes out with someone still beside it.",
	"ghost_alpha": "Bell Wraiths toll for every soul Velmorr counts.",
	"skeleton": "Crypt guards keep the catacomb gates. They forgot what they were guarding.",
	"skeleton_archer": "Bone archers draw with fingers that aren't there anymore.",
	"armored_skeleton": "Barrow Sentinels were buried in their armor. It didn't stop them.",
	"lm_skeleton": "Gravewardens dig as they fight. The hole is always your size.",
	"bone_white": "Ossuary thralls: Velmorr's count, made to walk.",
	"bone_yellow": "Gilded thralls were rich men. Velmorr kept the gold on them.",
	"greatsword_skeleton": "Grave Champions dueled for Velmorr's favor. The winner got to stay dead longer.",
	"lava_slime": "Slag from Asterion's forge that crawled off the anvil.",
	"hellbat": "Cinder bats carry embers from the forge to wherever there's still something to burn.",
	"hellhound": "Hellhounds follow heat. You are the warmest thing in the Highlands.",
	"demon_a": "Imps were the forge's bellows boys. They still blow on everything.",
	"ghost_hunter": "Pyre wraiths were hunters who reached Deepwood. They burn the way they came.",
	"black_knight_a": "Ash Knights wear Asterion's plate. Every rivet is a curse.",
	"black_knight_b": "Cannoneers feed their guns with forge-slag. Don't stand where they're aiming.",
	"warlock": "Slag warlocks shape molten iron into prayers.",
	"demon_b": "Hellfletchers fletch their arrows with burning feathers.",
	"black_knight_c": "Obsidian Paladins were forged, not born. Asterion's finest work.",
	"demon_c": "Gorehorns run at anything that moves and most things that don't.",
	"demon_e": "Scythe fiends reap the ash-fields of Deepwood. The harvest is you.",
	"demoness_b": "The Siren of Cinders sings the old watch-songs wrong.",
	"demoness_a": "The Ashen Bride waits at Pyreheart's side. She was promised a hunter.",
	"wyrd_apex": "Thornhide was the first beast Pyreheart woke. Brambles grew through its hide to hold the heat in.",
	"river_apex": "Gorrak held the ford against the Watch and kept their weapons on his wall. He charges blind: step aside, let him find the wall, and he'll be dazed long enough to bleed.",
	"moon_apex": "The Moon-Eater swallowed the night itself. The Dusk Ruins haven't been dark in three years.",
	"drowned_apex": "The Root-Eye's roots ran under the Refuge. It watched you sleep.",
	"ossuary_apex": "Velmorr counts the dead and raises them to keep the tally honest.",
	"winter_apex": "Sir Halvard swore to hold the wall. Pyreheart held him to it.",
	"underfire_apex": "The Cinder Golem is the slag of every warden Asterion ever forged, walking.",
	"pyro_apex": "Asterion forged the wardens' curse into iron and fitted each one himself.",
	"hell_apex": "Pyreheart: an ember older than the world, and the reason the fires went dark.",
}


const RELICS := {
	"thornhide_mantle": {"name": "Thornhide Mantle", "from": "wyrd_apex", "desc": "+1 heart. The pelt still bristles when something charges."},
	"ford_tusk": {"name": "Ford-Reaver's Tusk", "from": "river_apex", "desc": "Rolling tears a shockwave that erases nearby bullets."},
	"moon_fang": {"name": "Moon-Eater's Fang", "from": "moon_apex", "desc": "Every 5 grazes feeds your Bloodrush."},
	"root_lens": {"name": "Root-Eye Lens", "from": "drowned_apex", "desc": "+30% damage to elites and wardens. It sees where they're soft."},
	"bone_bell": {"name": "Bone King's Bell", "from": "ossuary_apex", "desc": "Once per hunt, cheat death: rise with 2 hearts as a toll clears the air."},
	"oath_plate": {"name": "Halvard's Oath-Plate", "from": "winter_apex", "desc": "The first blow of every onslaught wave and warden phase is turned aside."},
	"asterion_horn": {"name": "Asterion's Horn", "from": "pyro_apex", "desc": "Kills burst in forge-fire, scorching monsters nearby."},
	"cinder_core": {"name": "Cinder Core", "from": "underfire_apex", "desc": "Your war band hits 35% harder, and you hit 10% harder."},
	"pyre_ember": {"name": "Pyreheart Ember", "from": "hell_apex", "desc": "+25% damage, and your Art meter slowly fills on its own."},
	"hare_charm": {"name": "Corin's Hare", "from": "elite", "desc": "+12% move speed. Carved for luck by the Watch's scout."},
	"iron_bandage": {"name": "Iron Bandage", "from": "elite", "desc": "Flasks mend 3 hearts instead of 2."},
	"ember_coal": {"name": "Ember Coal", "from": "elite", "desc": "+20% damage while you're at half hearts or fewer."},
	"silver_pin": {"name": "Silver Flame Pin", "from": "elite", "desc": "Your war band takes 30% less damage. A Watch brooch, still warm."},
	"grave_salt": {"name": "Grave Salt", "from": "elite", "desc": "Monsters drop hearts more often."},
	"wolf_necklace": {"name": "Wolf-Tooth Necklace", "from": "elite", "desc": "Every kill feeds an extra point of Bloodrush."},
	"lantern_shard": {"name": "Lantern Shard", "from": "elite", "desc": "+35% Art meter from grazing bullets."},
}
const RELIC_ORDER := ["thornhide_mantle", "ford_tusk", "moon_fang", "root_lens", "bone_bell", "oath_plate", "asterion_horn", "cinder_core", "pyre_ember",
	"hare_charm", "iron_bandage", "ember_coal", "silver_pin", "grave_salt", "wolf_necklace", "lantern_shard"]

# Elite affixes. Later wilds stack more of them on every elite.
const AFFIXES := {
	"burning": {"name": "Burning", "color": Color(1.0, 0.55, 0.2), "desc": "leaves fire behind it"},
	"warded": {"name": "Warded", "color": Color(0.6, 0.8, 1.0), "desc": "a shield soaks the first blows"},
	"hasted": {"name": "Hasted", "color": Color(0.75, 1.0, 0.4), "desc": "moves and attacks faster"},
	"splitting": {"name": "Splitting", "color": Color(0.75, 0.45, 1.0), "desc": "bursts into lesser beasts"},
	"vampiric": {"name": "Vampiric", "color": Color(1.0, 0.25, 0.3), "desc": "mends the monsters around it"},
	"volatile": {"name": "Volatile", "color": Color(1.0, 0.95, 0.75), "desc": "explodes into a ring of fire"},
}
const AFFIX_COUNT := [1, 1, 1, 2, 2, 2, 3, 3]


static func relic_slots(cleared: int) -> int:
	return 2 + (1 if cleared >= 3 else 0) + (1 if cleared >= 6 else 0)


static func relic_for_apex(apex_id: String) -> String:
	for id in RELICS:
		if RELICS[id].from == apex_id:
			return id
	return ""


# The war band is the six heroes you didn't pick. They join one per warden in this order, skipping your own class.
const COMPANION_ORDER := ["iren", "harl", "fenn", "ossa", "corwin", "kestra", "maelis"]
const COMPANIONS := {
	"iren": {"class": "priest", "name": "Iren, the Refuge Healer", "short": "Iren", "role": "healer", "actor": "m_priest", "color": Color(1.0, 0.9, 0.55),
		"hp": 5, "speed": 230.0, "offset": -90.0, "slot": 2, "ranged": true, "damage": 8.0, "rate": 1.1,
		"blurb": "Mends one heart every few breaths, faster when you're failing. Raises the fallen. Throws a ward over you when the air fills with fire.",
		"barks": {
			"join": ["Someone has to keep you breathing.", "I packed bandages. Too many, I hope."],
			"lock": ["Stay where I can see you.", "I'm behind you. Don't make me run."],
			"warden": ["That thing has a heartbeat. So do you. Keep it.", "Breathe. I've got you."],
			"save": ["Not yet. Not today.", "Hold on to me!", "Stay with me!"],
			"revive": ["Up. Up! You don't get to stop.", "Back on your feet."],
			"ward": ["Under the light!", "Inside the ward, now!"],
			"ally_down": ["Hold them off, I'm coming!", "No, no, no..."],
			"revived": ["Thank you. Again.", "I'm still here."],
			"clear": ["Sit. Let me look at that.", "We're alive. Count it."],
		}},
	"harl": {"class": "soldier", "name": "Harl, the Road Watch", "short": "Harl", "role": "tank", "actor": "m_soldier", "color": Color(0.6, 0.78, 1.0),
		"hp": 10, "speed": 245.0, "offset": 70.0, "slot": 0, "ranged": false, "damage": 14.0, "rate": 0.9,
		"blurb": "Holds the front. His shield eats bullets that fly past him, and his war-cry drags beasts off you and onto his steel.",
		"barks": {
			"join": ["The road watch can hold a line. Let's find out how long.", "Halvard taught me to stand. I'll stand."],
			"lock": ["Shields! Form on me!", "Let them come."],
			"warden": ["Big one. Get behind me.", "I've seen worse. Not much worse."],
			"taunt": ["TO ME!", "Here, you filth!", "Eyes on ME!", "Come and take it!"],
			"ally_down": ["Man down! Cover them!", "Get them up!"],
			"revived": ["Back in the line.", "Still standing."],
			"clear": ["Line held.", "Good. Walk on."],
		}},
	"fenn": {"class": "archer", "name": "Fenn, the Woodland Scout", "short": "Fenn", "role": "dps", "actor": "m_archer", "color": Color(0.55, 1.0, 0.55),
		"hp": 6, "speed": 260.0, "offset": -60.0, "slot": 1, "ranged": true, "damage": 11.0, "rate": 0.5,
		"blurb": "Hangs back and looses arrows at whatever's closest. Every few seconds she fans five at once.",
		"barks": {
			"join": ["That was my father's bow on Gorrak's wall. I'm carrying it now.", "I know every root out there. Follow me."],
			"lock": ["Marking targets.", "I've got the high ones."],
			"warden": ["It's bigger than the map said.", "Aim for the eyes. Everything has eyes."],
			"skill": ["Loose!", "Fan out!", "Volley!"],
			"ally_down": ["Get up! I can't cover everyone!", "Someone's down!"],
			"revived": ["Ow. Thanks.", "Back on the string."],
			"clear": ["Marking this on the map.", "One more fire for the road."],
		}},
	"ossa": {"class": "armored_axeman", "name": "Ossa, the Woodcutter", "short": "Ossa", "role": "dps", "actor": "m_armored_axeman", "color": Color(1.0, 0.65, 0.4),
		"hp": 8, "speed": 225.0, "offset": 40.0, "slot": 3, "ranged": false, "damage": 34.0, "rate": 1.0,
		"blurb": "Wades in with a felling axe. Slow, wide swings that split whatever stands in front, and a charge when something's out of reach.",
		"barks": {
			"join": ["The trees out there stopped growing. I'll cut us a road.", "Forty years of logs. These are just softer."],
			"lock": ["Timber!", "Stand back, I swing wide."],
			"warden": ["That's a big tree.", "Heh. Big one."],
			"skill": ["Clear the path!", "Coming through!"],
			"ally_down": ["Get up, sapling!", "Hold on!"],
			"revived": ["Takes more than that.", "Still swinging."],
			"clear": ["Good wood.", "Chopped."],
		}},
	"corwin": {"class": "knight", "name": "Sir Corwin, Shield of the Watch", "short": "Corwin", "role": "tank", "actor": "w_corwin", "color": Color(0.55, 0.7, 1.0),
		"hp": 11, "speed": 235.0, "offset": 80.0, "slot": 4, "ranged": false, "damage": 16.0, "rate": 0.85,
		"blurb": "Plants his shield between you and the worst of it. Bullets die on its face, and his challenge pulls every beast nearby onto his sword.",
		"barks": {
			"join": ["Halvard knighted me. I'll earn it out here.", "Shield up. Walk behind me."],
			"lock": ["Shields! On me!", "Nothing passes."],
			"warden": ["Hold. Let it come to the shield.", "I've stood in front of worse. Once."],
			"taunt": ["FACE ME!", "To the shield!", "Here, beast!", "Look at ME!"],
			"ally_down": ["Cover them! I'm holding!", "Stay down, I've got you!"],
			"revived": ["Still sworn.", "Back to the line."],
			"clear": ["The line held.", "Well fought."],
		}},
	"kestra": {"class": "swordsman", "name": "Kestra, the Red Wind", "short": "Kestra", "role": "dps", "actor": "m_swordsman", "color": Color(1.0, 0.45, 0.5),
		"hp": 5, "speed": 285.0, "offset": 30.0, "slot": 5, "ranged": false, "damage": 15.0, "rate": 0.5, "lunge_cd": 2.6,
		"blurb": "The fastest blade on the road. Quick cuts on whatever's closest, and she darts across the field to finish anything that runs.",
		"barks": {
			"join": ["Try to keep up.", "I came to see a warden die. Let's go see one."],
			"lock": ["Finally.", "Dance with me."],
			"warden": ["Big. Slow. Mine.", "Watch its feet, not its eyes."],
			"skill": ["Too slow!", "There!", "Got you!"],
			"ally_down": ["Up! Now!", "Don't you dare quit on me!"],
			"revived": ["Didn't need it.", "...Thanks."],
			"clear": ["Again?", "Barely broke a sweat."],
		}},
	"maelis": {"class": "wizard", "name": "Maelis, Keeper of the Last Lamp", "short": "Maelis", "role": "dps", "actor": "m_wizard", "color": Color(0.78, 0.62, 1.0),
		"hp": 4, "speed": 230.0, "offset": -75.0, "slot": 6, "ranged": true, "damage": 10.0, "rate": 0.75,
		"shot": "fire", "shot_speed": 520.0, "homing": 3.0, "volley": "ring",
		"blurb": "Stays at the back and sends seeking fire after anything in reach. Every few breaths a ring of embers bursts from her lamp and burns the bullets around her.",
		"barks": {
			"join": ["The old songs say fire answers fire. Let's find out.", "I've read about this road for three winters. Time to walk it."],
			"lock": ["Embers ready.", "Stand clear of the lamp."],
			"warden": ["That's in the songs. Not the part with the ending.", "It burns the way he burns. Keep it busy."],
			"skill": ["Burn!", "Ring of embers!", "Light it up!"],
			"ally_down": ["No! Get up!", "Hold on, I'll keep them off you!"],
			"revived": ["The lamp's still lit.", "Thank you."],
			"clear": ["Write this down. Somebody.", "Quiet again."],
		}},
}

# Walking-out order for a hunter: every companion except the one who shares your class.
static func band_order(hunter_class: String) -> Array:
	var out: Array = []
	for id in COMPANION_ORDER:
		if String(COMPANIONS[id]["class"]) != hunter_class:
			out.append(id)
	return out


# How many wardens must fall before this companion joins a hunter of that class. -1 if they never do.
static func join_beat(hunter_class: String, id: String) -> int:
	return band_order(hunter_class).find(id)


static func joins_after(hunter_class: String, wardens: int) -> String:
	var order := band_order(hunter_class)
	return String(order[wardens]) if wardens < order.size() else ""


static func band_slots(cleared: int) -> int:
	return 1 + (1 if cleared >= 1 else 0) + (1 if cleared >= 3 else 0)


const PROLOGUE_OPEN := "Three winters since the Watch marched out and the fires went dark. Every night now the wilds walk on the Refuge walls.\n\nYou're what's left. "
const GATE_WAIT := {
	"iren": "Iren the healer has packed her satchel. She's waiting at the gate.",
	"harl": "Harl has taken his shield down off the watchroom wall. He's waiting at the gate.",
}


static func prologue_short(hunter_class: String) -> String:
	return PROLOGUE_OPEN + String(GATE_WAIT.get(joins_after(hunter_class, 0), ""))

const PROLOGUE := "Castle Refuge is the last hold of the Watch: once a hundred hunters who kept the fires burning along the frontier road.\n\nThree winters ago something woke under Deepwood. The old songs call it Pyreheart, an ember older than the world. Its heat soaked into the wilds, and the beasts grew wardens: the strongest of them, swollen and cursed into keeping each wild for it. The Watch marched out to put the wardens down. Not one came home, and the fires along the road went dark.\n\nYou're what's left. You, and the people of the Refuge who never meant to fight.\n\nIren the healer has already packed her satchel. She's waiting at the gate."

# Spoken at the Refuge gate the first time each companion marches out with you.
const FIRST_MARCH := {
	"iren": [
		["iren", "Halvard's company went out through this gate. A hundred of them, singing. My brother had the worst voice in the line."],
		["iren", "None of them came back through it. So let's be the ones who do."],
	],
	"harl": [
		["harl", "Last time this portcullis went up for the Watch, Halvard left me holding it. 'Keep the fires burning, Harl.'"],
		["harl", "Three winters I kept them. Now I'm going to go and light the rest."],
	],
	"fenn": [
		["fenn", "My father stopped right here the morning they marched. He turned around and promised he'd be home to string my first bow."],
		["fenn", "I strung it myself, the winter he didn't come back. Stay behind me in the woods. I know where the roots move."],
	],
	"ossa": [
		["ossa", "Forty years splitting logs inside these walls and I've never once walked out the gate."],
		["ossa", "Right. Point me at the trees that bite."],
	],
	"corwin": [
		["corwin", "I was meant to march with them. Broke my leg on the stairs the night before. Halvard laughed and told me to mind the gate."],
		["corwin", "Three winters minding a gate. I'm done minding it."],
	],
	"kestra": [
		["kestra", "So this is the famous gate. Smaller than the songs."],
		["kestra", "Don't wait for me out there. I'll be ahead of you."],
	],
	"maelis": [
		["maelis", "I've kept the chapel lamp burning every night since they left. Someone else can trim the wick now."],
		["maelis", "The songs say Pyreheart can be put out. They don't say how. I mean to read the last verse with my own eyes."],
	],
}

# Each companion's own moment, the first time they walk into the wild that matters to them.
const MOMENTS := {
	"fenn": {"region": 3, "lines": [
		["fenn", "Look at the wall. A running hare, scratched into the stone. That's my father's mark."],
		["fenn", "He scouted the road ahead of the Watch. He got this far down. Further than anyone knew."],
		["fenn", "I'll follow his marks as long as they go."],
	]},
	"iren": {"region": 4, "lines": [
		["iren", "Do you hear that? Down there they're counting. Velmorr counts the Watch like coins."],
		["iren", "Aldric went out with Halvard's company. If he's down here, I'll be the one to lay him to rest. Not you. Me."],
	]},
	"harl": {"region": 5, "lines": [
		["harl", "Frost on the stones. Halvard's last post was up here. The Watch held this garrison against the winter."],
		["harl", "If he's still standing that wall, he'll know my voice. I was the one he left behind. Let me go first."],
	]},
	"ossa": {"region": 7, "lines": [
		["ossa", "These were the oldest trees on the frontier. My grandfather wouldn't cut them. Said they'd earned their rest."],
		["ossa", "Listen. No birds, no wind in the leaves. Nothing growing. It's like a held breath."],
		["ossa", "Let's find what's holding it and make it breathe out."],
	]},
	"corwin": {"region": 5, "lines": [
		["corwin", "The garrison banner's still up. Frozen stiff, but up."],
		["corwin", "He held it. Of course he held it. If he's still on that wall, I'll stand where he can see me."],
	]},
	"kestra": {"region": 6, "lines": [
		["kestra", "Hear that? Hammers. Someone's still working the forge."],
		["kestra", "Every warden we've cut down wore iron from here. Let's go meet the smith."],
	]},
	"maelis": {"region": 7, "lines": [
		["maelis", "This is the verse. 'Where the old wood holds its breath, the ember sleeps beneath the roots.'"],
		["maelis", "It isn't sleeping anymore. Stay close to the lamp."],
	]},
}

# "with" lines play when that companion has joined you, "without" when they haven't (or share your class).
const CHRONICLE := [
	{"title": "Thornhide's Brooch", "body": "Tangled in Thornhide's pelt you find a Watch-brooch: the silver fire of Captain Halvard's company. The Watch didn't just die out here. The wilds wore them.",
		"with": {"harl": "When you show it to Harl, he goes very quiet, and pins it inside his collar.", "corwin": "Corwin turns the brooch over in his gauntlet. Halvard pinned one just like it on him, the day he was knighted."}},
	{"title": "The Ford-Reaver's Wall", "body": "Gorrak kept trophies on a wall of river-stones: helms, horns, a scout's longbow carved with a running hare.",
		"with": {"fenn": "Fenn knows that bow. It was her father's. She doesn't cry. She restrings it."},
		"without": {"fenn": "You take the bow down and carry it home. Someone at the Refuge will know the hare."}},
	{"title": "Night Returns", "body": "With the Moon-Eater dead, the sky over the Dusk Ruins finally goes dark. The first real night in three years."},
	{"title": "What the Eye Saw", "body": "The Root-Eye's roots ran for miles, all the way under the Refuge walls. It wasn't guarding the caverns. It was watching you, every night, from beneath your own floor.\n\nPyreheart knows you're coming."},
	{"title": "The Bone King's Count", "body": "Velmorr raised the Watch's dead to stand in his court. Aldric, Iren's brother, is among them, still in his hunter's coat.",
		"with": {"iren": "Iren lays him down properly this time, and says the words no one said three winters ago."},
		"without": {"iren": "You lay him down gently and take his hunter's coat home to Iren. She'll want to say the words herself."}},
	{"title": "The Frozen Oath", "body": "Sir Halvard, captain of the Watch, held the frozen garrison for three winters after his heart stopped. He swore to hold the wall, and Pyreheart kept him to it.",
		"with": {"harl": "Harl closes his captain's eyes. \"Oath's done, sir. You can rest.\"", "corwin": "Corwin kneels in the snow beside the man who knighted him, and lays his own sword across Halvard's chest."},
		"without": {"harl": "You close the captain's eyes. Harl will want to hear it was done gently."}},
	{"title": "The Forge of Wardens", "body": "Every warden you've killed wore iron from Asterion's anvil. The minotaur forged the curse into steel and fitted each one himself.\n\nThe forge-hall goes cold. Past the highlands, Deepwood burns red on the horizon."},
	{"title": "Dawn on the Frontier", "body": "Pyreheart burns out in the heart of Deepwood. The wilds lie down, and the wardens' fires go cold one by one, all the way back to the Refuge.\n\nThe watch on the walls sees the dawn come up quiet for the first time anyone can remember."},
]

# Told when a companion joins, whichever warden's fall brings them out.
const JOIN_TALES := {
	"iren": "Iren has packed and repacked her satchel three times. \"Someone has to keep you breathing out there.\"",
	"harl": "Harl takes his shield down off the watchroom wall. \"Halvard left me to hold the walls. They're better held from out there.\"",
	"fenn": "Fenn has been waiting at the gate with her father's quiver. \"He scouted every road out there. I know his marks. Follow me.\"",
	"ossa": "Ossa sets down her felling axe, then picks it back up. \"Forty years of logs. The trees out there stopped growing. I'll cut you a road.\"",
	"corwin": "Sir Corwin was the last knight Halvard ever made, left behind with a broken leg the morning the Watch marched. The leg healed crooked. His oath didn't. \"I was meant to be out there with them. Let me be out there with you.\"",
	"kestra": "A duelist in a red sash walks up the road alone and asks who's been killing wardens. Kestra came from the southern towns to see it done. \"Point me at the next one.\"",
	"maelis": "Maelis kept the chapel lamp lit for three winters, reading the old songs about Pyreheart by its light. Now she's found the verse that says how it burns out. \"Fire answers fire. Take me to it.\"",
}
const SLOT_WORDS := ["", "first", "second", "third", "fourth"]


static func chronicle_body(region: int, hunter_class: String) -> String:
	var ch: Dictionary = CHRONICLE[region]
	var cleared := region + 1
	var parts: Array = [String(ch.body)]
	for id in COMPANION_ORDER:
		var beat := join_beat(hunter_class, id)
		var joined := beat >= 0 and beat < cleared
		var extra: Dictionary = ch.get("with" if joined else "without", {})
		if extra.has(id):
			parts.append(String(extra[id]))
	var joiner := joins_after(hunter_class, cleared)
	if joiner != "":
		parts.append(String(JOIN_TALES[joiner]))
		var tag := "%s JOINS THE WAR BAND." % String(COMPANIONS[joiner].short).to_upper()
		if band_slots(cleared) > band_slots(cleared - 1):
			tag += " A %s companion may walk with you." % SLOT_WORDS[band_slots(cleared)]
		parts.append(tag)
	return "\n\n".join(parts)
