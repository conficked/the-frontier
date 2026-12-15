extends RefCounted

const PEOPLE := {
	"blacksmith": {"name": "Brannoc", "job": "Smith", "lines": [
		"Brannoc. I strike for the forge. Nails, hinges, the boring iron.",
		"Garrow wants nails by the barrel. I dream in nail heads now.",
		"First thing I'm making in peacetime? A plough. Then another.",
	]},
	"baker": {"name": "Tamsin", "job": "Baker", "lines": [
		"I'm Tamsin. Bread's rationed, but the smell isn't. Breathe deep.",
		"That dog took a whole loaf off the sill again. I left it there.",
		"Full flour sacks. I'd forgotten how heavy a good morning is.",
	]},
	"bard": {"name": "Lark", "job": "Bard", "lines": [
		"Lark. I sing the names Odile writes down, so nobody forgets them.",
		"Gran says I rush the third verse. Gran says that about everything.",
		"I wrote a song with no names to mourn in it. It's very short.",
	]},
	"dog": {"name": "Pim", "job": "Dog", "lines": [
		"A scruffy dog named Pim leans his whole weight against your shin.",
		"Pim drops a stolen crust at your feet, then thinks better of it.",
		"Pim sleeps in the open gateway, belly up, afraid of nothing.",
	]},
	"scribe": {"name": "Odile", "job": "Scribe", "lines": [
		"Odile. I keep the roll of everyone inside these walls. You're on it.",
		"Lark sings my lists back to me. Somehow he mangles the spelling.",
		"I've started a new roll. Births, weddings. The ink lasts longer.",
	]},
	"carpenter": {"name": "Garrow", "job": "Carpenter", "lines": [
		"Garrow. Came up the woodland road once the bear stopped walking it.",
		"Brannoc's nails bend if you look at them. Don't tell him I said so.",
		"Building a porch. Nobody's built a porch here in years. Just walls.",
	]},
	"fishwife": {"name": "Agna", "job": "Fishwife", "lines": [
		"Agna. Brought my nets over the ford the day the riders scattered.",
		"Tamsin trades me rolls for trout. Best bargain on the frontier.",
		"River's running clear to the sea. Fish don't know there was a war.",
	]},
	"herbalist": {"name": "Bettony", "job": "Herbalist", "lines": [
		"Bettony. Moonwort only flowers in true dark. I waited three years.",
		"Pim ate my foxglove again. He's fine. The foxglove is not.",
		"I'm planting a bed by the gate. Nothing useful. Just pretty.",
	]},
	"lamplighter": {"name": "Tobin", "job": "Lamplighter", "lines": [
		"Tobin. I light the lamps. Slept on rooftops till the cellars went quiet.",
		"Da says I waste oil. Da says that about every lamp I've ever lit.",
		"Some nights now I leave a lamp unlit, just to see the stars.",
	]},
	"gravedigger": {"name": "Hesk", "job": "Gravedigger", "lines": [
		"Hesk. I dug the catacombs once. Came back when they stopped digging out.",
		"My boy Tobin lights a lamp for every grave I close. Wastes oil.",
		"Laid the last of them down proper. My spade can rest now too.",
	]},
	"veteran": {"name": "Marten", "job": "Veteran", "lines": [
		"Marten. Halvard turned me away, too old to march. I hated him for it.",
		"I drill the children with broom handles. Odile keeps the score.",
		"Hung my old sword over the hearth. Rust can have it.",
	]},
	"peddler": {"name": "Sefa", "job": "Peddler", "lines": [
		"Sefa. My wagon sat three winters under the forge-smoke. It rolls again.",
		"Agna swears my ribbons are stolen. They are. From a better peddler.",
		"First caravan south in years. I'm taking Tamsin's bread to sell.",
	]},
	"storyteller": {"name": "Ysolde", "job": "Storyteller", "lines": [
		"Ysolde. I'm Lark's gran. I came out of the cellar when the dawn did.",
		"Every tale I know ended badly. I'm told I need new ones now.",
		"Sit. Once there was a frontier, and the fires came back. That's all.",
	]},
}
