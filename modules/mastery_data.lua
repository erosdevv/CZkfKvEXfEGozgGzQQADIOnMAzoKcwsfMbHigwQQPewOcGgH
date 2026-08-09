-- mastery_data.lua
-- Loomian Mastery task database (from wiki Loomian_Mastery).
-- Generated from https://loomian-legacy.fandom.com/wiki/Loomian_Mastery
local MasteryData = {}

MasteryData.TASK_LABELS = {
	Experience = "Earn Experience",
	Evolutions = "Discover evolutionary stages",
	Levels = "Level up",
	Bond = "Form a perfect bond",
	KnockOut = "Knock out in battle",
	KnockOutOthers = "Knock out other Loomians",
	KnockOutEffective = "Knock out with super-effective move",
	Capture = "Capture",
	Rally = "Rally",
	Critical = "Deal Critical Hits",
	Burn = "Burn other Loomians",
	Frostbite = "Inflict frostbite",
	Paralyze = "Paralyze other Loomians",
	Poison = "Poison other Loomians",
	Sleep = "Put others to sleep",
	Damage = "Deal damage in battle",
}

MasteryData.FIGHT_TASKS = {
	Experience = true,
	Damage = true,
	KnockOut = true,
	KnockOutOthers = true,
	KnockOutEffective = true,
	Levels = true,
	Critical = true,
	Burn = true,
	Frostbite = true,
	Paralyze = true,
	Poison = true,
	Sleep = true,
}

MasteryData.CAPTURE_TASKS = { Capture = true }
MasteryData.RALLY_TASKS = { Rally = true }
MasteryData.MANUAL_TASKS = { Evolutions = true, Bond = true }

MasteryData.FAMILIES = {
	{
		base = "Embit",
		members = { "Embit", "Rabburn", "Searknight" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Experience", value = 30000, reward = 300 },
			{ task = "Rally", value = 50, reward = 400 },
			{ task = "KnockOutOthers", value = 30, reward = 100 },
		},
	},
	{
		base = "Dripple",
		members = { "Dripple", "Reptide", "Luminami" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Experience", value = 30000, reward = 300 },
			{ task = "Rally", value = 50, reward = 400 },
			{ task = "KnockOutOthers", value = 30, reward = 100 },
		},
	},
	{
		base = "Fevine",
		members = { "Fevine", "Felver", "Tahtab" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Experience", value = 30000, reward = 300 },
			{ task = "Rally", value = 50, reward = 400 },
			{ task = "KnockOutOthers", value = 30, reward = 100 },
		},
	},
	{
		base = "Eaglit",
		members = { "Eaglit", "Torprey", "Falkyrie" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Experience", value = 30000, reward = 300 },
			{ task = "Rally", value = 50, reward = 400 },
			{ task = "KnockOutOthers", value = 30, reward = 100 },
		},
	},
	{
		base = "Vambat",
		members = { "Vambat", "Dimpire", "Vesperatu" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Experience", value = 30000, reward = 300 },
			{ task = "Rally", value = 50, reward = 400 },
			{ task = "KnockOutOthers", value = 30, reward = 100 },
		},
	},
	{
		base = "Snocub",
		members = { "Snocub", "Snowki", "Himbrr" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Experience", value = 30000, reward = 300 },
			{ task = "Rally", value = 50, reward = 400 },
			{ task = "KnockOutOthers", value = 30, reward = 100 },
		},
	},
	{
		base = "Weevolt",
		members = { "Weevolt", "Stozap", "Zuelong" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Experience", value = 30000, reward = 300 },
			{ task = "Rally", value = 50, reward = 400 },
			{ task = "KnockOutOthers", value = 30, reward = 100 },
		},
	},
	{
		base = "Twilat",
		members = { "Twilat", "Umbrat", "Luxoar", "Tiklipse" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Capture", value = 10, reward = 200 },
			{ task = "KnockOut", value = 20, reward = 400 },
			{ task = "Rally", value = 10, reward = 200 },
		},
	},
	{
		base = "Cathorn",
		members = { "Cathorn", "Propae", "Cynamoth", "Sumobito" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Paralyze", value = 10, reward = 200 },
			{ task = "Sleep", value = 10, reward = 200 },
			{ task = "KnockOutOthers", value = 25, reward = 300 },
		},
	},
	{
		base = "Twittle",
		members = { "Twittle", "Paratweet", "Avitross" },
		tasks = {
			{ task = "Damage", value = 1000, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "KnockOut", value = 15, reward = 200 },
		},
	},
	{
		base = "Pyder",
		members = { "Pyder", "Swolder" },
		tasks = {
			{ task = "Rally", value = 20, reward = 300 },
			{ task = "Levels", value = 30, reward = 200 },
			{ task = "Damage", value = 1000, reward = 200 },
			{ task = "Capture", value = 5, reward = 300 },
		},
	},
	{
		base = "Antsee",
		members = { "Antsee", "Florant" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Rally", value = 20, reward = 400 },
			{ task = "KnockOutOthers", value = 10, reward = 100 },
		},
	},
	{
		base = "Grubby",
		members = { "Grubby", "Coonucopia", "Terrafly", "Terraclaw" },
		tasks = {
			{ task = "KnockOut", value = 20, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Levels", value = 30, reward = 400 },
			{ task = "Evolutions", value = "all", reward = 100 },
		},
	},
	{
		base = "Kleptyke",
		members = { "Kleptyke", "Ragoon" },
		tasks = {
			{ task = "Damage", value = 800, reward = 200 },
			{ task = "KnockOut", value = 10, reward = 400 },
			{ task = "Rally", value = 20, reward = 100 },
			{ task = "Capture", value = 5, reward = 300 },
		},
	},
	{
		base = "Babore",
		members = { "Babore", "Boarrok" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "KnockOut", value = 15, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Geklow",
		members = { "Geklow", "Eleguana" },
		tasks = {
			{ task = "Bond", value = "", reward = 500 },
			{ task = "Rally", value = 5, reward = 100 },
			{ task = "KnockOutEffective", value = 5, reward = 200 },
			{ task = "Critical", value = 10, reward = 200 },
		},
	},
	{
		base = "Slugling",
		members = { "Slugling", "Escargrow", "Gastroak" },
		tasks = {
			{ task = "KnockOut", value = 15, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Experience", value = 20000, reward = 300 },
		},
	},
	{
		base = "Kabunga",
		members = { "Kabunga", "Wiki-Wiki", "Chartiki", "Waka-Laka", "Thawmin" },
		tasks = {
			{ task = "Evolutions", value = 3, reward = 400 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "KnockOutOthers", value = 15, reward = 200 },
			{ task = "Experience", value = 15000, reward = 200 },
		},
	},
	{
		base = "Shawchi",
		members = { "Shawchi" },
		tasks = {
			{ task = "KnockOut", value = 5, reward = 300 },
			{ task = "Capture", value = 5, reward = 400 },
			{ task = "Rally", value = 5, reward = 100 },
			{ task = "Damage", value = 1000, reward = 200 },
		},
	},
	{
		base = "Rakrawla",
		members = { "Rakrawla", "Sedimars" },
		tasks = {
			{ task = "Levels", value = 30, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "KnockOut", value = 10, reward = 300 },
			{ task = "Damage", value = 500, reward = 200 },
		},
	},
	{
		base = "Gumpod",
		members = { "Gumpod", "Ventacean" },
		tasks = {
			{ task = "Burn", value = 5, reward = 400 },
			{ task = "Bond", value = "", reward = 400 },
			{ task = "KnockOutEffective", value = 5, reward = 100 },
			{ task = "Rally", value = 5, reward = 100 },
		},
	},
	{
		base = "Phancub",
		members = { "Phancub", "Ursoul", "Ursnac" },
		tasks = {
			{ task = "KnockOutOthers", value = 10, reward = 200 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "Experience", value = 15000, reward = 200 },
			{ task = "Bond", value = "", reward = 400 },
		},
	},
	{
		base = "Whispup",
		members = { "Whispup", "Revenine" },
		tasks = {
			{ task = "Levels", value = 30, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "KnockOutOthers", value = 30, reward = 300 },
			{ task = "KnockOutEffective", value = 15, reward = 200 },
		},
	},
	{
		base = "Skilava",
		members = { "Skilava", "Geksplode", "Eruptidon" },
		tasks = {
			{ task = "Damage", value = 1000, reward = 300 },
			{ task = "KnockOutOthers", value = 20, reward = 200 },
			{ task = "KnockOut", value = 15, reward = 200 },
			{ task = "Critical", value = 15, reward = 300 },
		},
	},
	{
		base = "Craytal",
		members = { "Craytal", "Krakaloa", "Volkaloa", "Festifir", "Leshent" },
		tasks = {
			{ task = "Evolutions", value = 3, reward = 400 },
			{ task = "Rally", value = 15, reward = 200 },
			{ task = "Damage", value = 1000, reward = 200 },
			{ task = "KnockOutEffective", value = 10, reward = 200 },
		},
	},
	{
		base = "Igneol",
		members = { "Igneol", "Chrysite", "Obsidrugon" },
		tasks = {
			{ task = "Capture", value = 2, reward = 300 },
			{ task = "Levels", value = 30, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "Evolutions", value = "all", reward = 200 },
		},
	},
	{
		base = "Cafnote",
		members = { "Cafnote", "Cafnote-F", "Trumbull", "Mootune" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 300 },
			{ task = "Experience", value = 15000, reward = 200 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Bond", value = "", reward = 300 },
		},
	},
	{
		base = "Gobbidemic",
		members = { "Gobbidemic" },
		tasks = {
			{ task = "Capture", value = 5, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "KnockOut", value = 5, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Icigool",
		members = { "Icigool" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "KnockOutOthers", value = 30, reward = 400 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Pyramind",
		members = { "Pyramind", "Pharoglyph" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Capture", value = 3, reward = 300 },
			{ task = "KnockOutOthers", value = 20, reward = 200 },
		},
	},
	{
		base = "Burroach",
		members = { "Burroach", "Garbantis" },
		tasks = {
			{ task = "Capture", value = 3, reward = 200 },
			{ task = "KnockOut", value = 15, reward = 200 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Rally", value = 10, reward = 300 },
		},
	},
	{
		base = "Whimpor",
		members = { "Whimpor", "Stratusoar" },
		tasks = {
			{ task = "Damage", value = 1000, reward = 200 },
			{ task = "Bond", value = "", reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Territi",
		members = { "Territi", "Dyeborg" },
		tasks = {
			{ task = "Levels", value = 30, reward = 200 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "KnockOutOthers", value = 40, reward = 400 },
			{ task = "Damage", value = 1000, reward = 200 },
		},
	},
	{
		base = "Operaptor",
		members = { "Operaptor", "Concredon", "Tyrecks" },
		tasks = {
			{ task = "KnockOut", value = 3, reward = 300 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 300 },
			{ task = "Rally", value = 10, reward = 100 },
		},
	},
	{
		base = "Chompactor",
		members = { "Chompactor", "Munchweel" },
		tasks = {
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "KnockOut", value = 10, reward = 200 },
			{ task = "Experience", value = 20000, reward = 400 },
			{ task = "KnockOutEffective", value = 5, reward = 200 },
		},
	},
	{
		base = "Scorb",
		members = { "Scorb", "Veylens", "Gardrone" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 400 },
			{ task = "Paralyze", value = 1, reward = 200 },
			{ task = "Burn", value = 1, reward = 200 },
			{ task = "Frostbite", value = 1, reward = 200 },
		},
	},
	{
		base = "Poochrol",
		members = { "Poochrol", "Hunder" },
		tasks = {
			{ task = "KnockOutOthers", value = 35, reward = 200 },
			{ task = "Levels", value = 30, reward = 200 },
			{ task = "Damage", value = 1500, reward = 200 },
			{ task = "Bond", value = "", reward = 300 },
		},
	},
	{
		base = "Goppie",
		members = { "Goppie", "Arapaigo" },
		tasks = {
			{ task = "Capture", value = 10, reward = 300 },
			{ task = "KnockOutOthers", value = 20, reward = 200 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "Rally", value = 20, reward = 300 },
		},
	},
	{
		base = "Pyke",
		members = { "Pyke", "Skelic" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Experience", value = 25000, reward = 500 },
		},
	},
	{
		base = "Zaleo",
		members = { "Zaleo", "Joltooth" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Experience", value = 25000, reward = 500 },
		},
	},
	{
		base = "Dobo",
		members = { "Dobo", "Infernix" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Experience", value = 25000, reward = 500 },
		},
	},
	{
		base = "Kyogo",
		members = { "Kyogo", "Dorogo" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Experience", value = 25000, reward = 500 },
		},
	},
	{
		base = "Wiledile",
		members = { "Wiledile", "Mawamurk" },
		tasks = {
			{ task = "KnockOut", value = 15, reward = 200 },
			{ task = "Critical", value = 10, reward = 400 },
			{ task = "Rally", value = 20, reward = 200 },
			{ task = "Levels", value = 45, reward = 200 },
		},
	},
	{
		base = "Ampole",
		members = { "Ampole", "Amphiton", "Meditoad" },
		tasks = {
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Paralyze", value = 10, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Pwuff",
		members = { "Pwuff", "Bloatox", "Barblast" },
		tasks = {
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Levels", value = 40, reward = 100 },
			{ task = "Critical", value = 10, reward = 400 },
			{ task = "Poison", value = 10, reward = 300 },
		},
	},
	{
		base = "Swimp",
		members = { "Swimp", "Snapr", "Garlash" },
		tasks = {
			{ task = "KnockOut", value = 15, reward = 200 },
			{ task = "Rally", value = 20, reward = 200 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Hydrini",
		members = { "Hydrini", "Bezeldew", "Deludrix" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 300 },
			{ task = "KnockOutOthers", value = 45, reward = 200 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Ceratot",
		members = { "Ceratot", "Trepodon", "Colossotrops" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Cupoink",
		members = { "Cupoink", "Hoganosh" },
		tasks = {
			{ task = "KnockOutEffective", value = 15, reward = 200 },
			{ task = "Burn", value = 5, reward = 300 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "Damage", value = 2000, reward = 300 },
		},
	},
	{
		base = "Mochibi",
		members = { "Mochibi", "Totemochi", "Mocho" },
		tasks = {
			{ task = "KnockOutEffective", value = 15, reward = 200 },
			{ task = "Frostbite", value = 3, reward = 300 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "Damage", value = 2000, reward = 300 },
		},
	},
	{
		base = "Gwurm",
		members = { "Gwurm", "Odasho", "Spreezy" },
		tasks = {
			{ task = "KnockOutEffective", value = 15, reward = 200 },
			{ task = "Rally", value = 20, reward = 300 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "Damage", value = 2000, reward = 300 },
		},
	},
	{
		base = "Pipsee",
		members = { "Pipsee", "Dandylil", "Whippledriff" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 300 },
			{ task = "KnockOutOthers", value = 45, reward = 200 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Vari",
		members = { "Vari", "Cervolen", "Wendolen", "Kirolen", "Zepholen", "Venolen", "Wresolen", "Buzzolen", "Tundrolen", "Pyrolen", "Hydrolen" },
		tasks = {
			{ task = "Capture", value = 1, reward = 400 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "Rally", value = 20, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 200 },
		},
	},
	{
		base = "Copling",
		members = { "Copling", "Copperage", "Oxidrake" },
		tasks = {
			{ task = "KnockOutEffective", value = 10, reward = 200 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Capture", value = 3, reward = 300 },
		},
	},
	{
		base = "Spirivii",
		members = { "Spirivii", "Eidohusk", "Harvesect" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 200 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "KnockOutOthers", value = 30, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
		},
	},
	{
		base = "Snowl",
		members = { "Snowl", "Stricicle", "Wintrix" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "KnockOutEffective", value = 10, reward = 200 },
			{ task = "Frostbite", value = 2, reward = 300 },
		},
	},
	{
		base = "Snagull",
		members = { "Snagull", "Snagulp", "Snagoop" },
		tasks = {
			{ task = "Poison", value = 5, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Damage", value = 2000, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
		},
	},
	{
		base = "Makame",
		members = { "Makame", "Makoro", "Tsukame" },
		tasks = {
			{ task = "Capture", value = 3, reward = 300 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 200 },
			{ task = "Damage", value = 3000, reward = 300 },
		},
	},
	{
		base = "Cavenish",
		members = { "Cavenish", "Banfino" },
		tasks = {
			{ task = "KnockOutOthers", value = 25, reward = 300 },
			{ task = "Damage", value = 2000, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "Experience", value = 20000, reward = 200 },
		},
	},
	{
		base = "Kanki",
		members = { "Kanki", "Kanibo" },
		tasks = {
			{ task = "KnockOutOthers", value = 30, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
		},
	},
	{
		base = "Sharpod",
		members = { "Sharpod", "Samarine" },
		tasks = {
			{ task = "KnockOutEffective", value = 15, reward = 400 },
			{ task = "Experience", value = 20000, reward = 100 },
			{ task = "Capture", value = 3, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
		},
	},
	{
		base = "Lumica",
		members = { "Lumica", "Lumello" },
		tasks = {
			{ task = "Poison", value = 5, reward = 400 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Capture", value = 4, reward = 200 },
			{ task = "Rally", value = 10, reward = 100 },
		},
	},
	{
		base = "Polypi",
		members = { "Polypi", "Laphyra", "Jellusa" },
		tasks = {
			{ task = "KnockOutOthers", value = 20, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Rally", value = 10, reward = 300 },
			{ task = "Experience", value = 20000, reward = 200 },
		},
	},
	{
		base = "Taoshi",
		members = { "Taoshi", "Taoshinu" },
		tasks = {
			{ task = "Capture", value = 5, reward = 300 },
			{ task = "KnockOutOthers", value = 30, reward = 200 },
			{ task = "Rally", value = 20, reward = 200 },
			{ task = "Damage", value = 3000, reward = 300 },
		},
	},
	{
		base = "Kittone",
		members = { "Kittone", "Lyricat" },
		tasks = {
			{ task = "Rally", value = 25, reward = 300 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "Experience", value = 25000, reward = 300 },
		},
	},
	{
		base = "Boonary",
		members = { "Boonary" },
		tasks = {
			{ task = "KnockOutOthers", value = 30, reward = 300 },
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 3000, reward = 400 },
		},
	},
	{
		base = "Somata",
		members = { "Somata", "Clionae" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "KnockOutOthers", value = 15, reward = 300 },
			{ task = "Rally", value = 5, reward = 200 },
			{ task = "Damage", value = 2000, reward = 300 },
		},
	},
	{
		base = "Cinnaboo",
		members = { "Cinnaboo", "Cinnogre" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Rally", value = 25, reward = 200 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
		},
	},
	{
		base = "Swirelle",
		members = { "Swirelle" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
		},
	},
	{
		base = "Swishy",
		members = { "Swishy", "Fiscarna" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
		},
	},
	{
		base = "Bunpuff",
		members = { "Bunpuff", "Bunnecki" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
		},
	},
	{
		base = "Dractus",
		members = { "Dractus", "Frutress", "Seedrake" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
		},
	},
	{
		base = "Volpup",
		members = { "Volpup", "Halvantic" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
		},
	},
	{
		base = "Impkin",
		members = { "Impkin", "Grimmick", "Imperior" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
		},
	},
	{
		base = "Mistlebud",
		members = { "Mistlebud", "Hollibunch" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
		},
	},
	{
		base = "Cryocub",
		members = { "Cryocub", "Barbadger" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
		},
	},
	{
		base = "Kyeggo",
		members = { "Kyeggo", "Doreggo", "Dreggodyne" },
		tasks = {
			{ task = "Damage", value = 2500, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "KnockOutEffective", value = 8, reward = 200 },
			{ task = "Experience", value = 25000, reward = 300 },
		},
	},
	{
		base = "Wispur",
		members = { "Wispur", "Lampurge", "Charonyx" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 300 },
			{ task = "KnockOutOthers", value = 45, reward = 200 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Smoal",
		members = { "Smoal", "Charkiln", "Billoforge" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 300 },
			{ task = "KnockOutOthers", value = 45, reward = 200 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "KnockOutEffective", value = 15, reward = 300 },
		},
	},
	{
		base = "Sherbot",
		members = { "Sherbot" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "KnockOutEffective", value = 6, reward = 300 },
			{ task = "Rally", value = 10, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
		},
	},
	{
		base = "Llamba",
		members = { "Llamba", "Choochew", "Loomala" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 400 },
			{ task = "Capture", value = 1, reward = 200 },
			{ task = "Rally", value = 10, reward = 100 },
			{ task = "Damage", value = 2000, reward = 200 },
		},
	},
	{
		base = "Fentern",
		members = { "Fentern", "Weaselin" },
		tasks = {
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "Damage", value = 1500, reward = 200 },
			{ task = "Capture", value = 3, reward = 400 },
			{ task = "Experience", value = 20000, reward = 200 },
		},
	},
	{
		base = "Singeel",
		members = { "Singeel", "Moreel" },
		tasks = {
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "Capture", value = 5, reward = 300 },
			{ task = "Experience", value = 20000, reward = 400 },
			{ task = "Rally", value = 5, reward = 100 },
		},
	},
	{
		base = "Crabushi",
		members = { "Crabushi", "Crabtana" },
		tasks = {
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "KnockOutOthers", value = 10, reward = 300 },
			{ task = "Rally", value = 10, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
		},
	},
	{
		base = "Teripod",
		members = { "Teripod", "Teridescent" },
		tasks = {
			{ task = "KnockOutEffective", value = 10, reward = 200 },
			{ task = "Damage", value = 1500, reward = 300 },
			{ task = "Rally", value = 5, reward = 300 },
			{ task = "Experience", value = 15000, reward = 200 },
		},
	},
	{
		base = "Skampi",
		members = { "Skampi", "Prawnsu", "Shrimposte" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 400 },
			{ task = "Capture", value = 5, reward = 200 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "Damage", value = 1000, reward = 200 },
		},
	},
	{
		base = "Dokan",
		members = { "Dokan", "Dokumori" },
		tasks = {
			{ task = "KnockOutEffective", value = 10, reward = 200 },
			{ task = "Damage", value = 1500, reward = 300 },
			{ task = "Rally", value = 5, reward = 300 },
			{ task = "Experience", value = 15000, reward = 200 },
		},
	},
	{
		base = "Mirrami",
		members = { "Mirrami", "Mirraith" },
		tasks = {
			{ task = "Rally", value = 10, reward = 300 },
			{ task = "Damage", value = 2000, reward = 300 },
			{ task = "Experience", value = 10000, reward = 200 },
			{ task = "KnockOutEffective", value = 5, reward = 200 },
		},
	},
	{
		base = "Kayute",
		members = { "Kayute", "Kayappa", "Kramboss" },
		tasks = {
			{ task = "Experience", value = 10000, reward = 300 },
			{ task = "Damage", value = 1000, reward = 200 },
			{ task = "KnockOutEffective", value = 10, reward = 200 },
			{ task = "Rally", value = 10, reward = 300 },
		},
	},
	{
		base = "Leopaw",
		members = { "Leopaw", "Chienta" },
		tasks = {
			{ task = "Experience", value = 10000, reward = 200 },
			{ task = "Damage", value = 1000, reward = 300 },
			{ task = "KnockOutEffective", value = 10, reward = 300 },
			{ task = "Rally", value = 10, reward = 200 },
		},
	},
	{
		base = "Eyebrella",
		members = { "Eyebrella", "Parasoul" },
		tasks = {
			{ task = "KnockOut", value = 5, reward = 400 },
			{ task = "Experience", value = 10000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "Rally", value = 5, reward = 100 },
		},
	},
	{
		base = "Lissen",
		members = { "Lissen", "Biwarned" },
		tasks = {
			{ task = "KnockOut", value = 5, reward = 400 },
			{ task = "Experience", value = 10000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "Rally", value = 5, reward = 100 },
		},
	},
	{
		base = "Lantot",
		members = { "Lantot", "Lantorch" },
		tasks = {
			{ task = "KnockOut", value = 5, reward = 400 },
			{ task = "Experience", value = 10000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "Rally", value = 5, reward = 100 },
		},
	},
	{
		base = "Milgoo",
		members = { "Milgoo", "Rancidor" },
		tasks = {
			{ task = "KnockOut", value = 5, reward = 400 },
			{ task = "Experience", value = 10000, reward = 300 },
			{ task = "Damage", value = 2000, reward = 200 },
			{ task = "Rally", value = 5, reward = 100 },
		},
	},
	{
		base = "Nautling",
		members = { "Nautling", "Nautillect", "Naukout" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Yutiny",
		members = { "Yutiny", "Yuteen", "Yutyphoon" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Venile",
		members = { "Venile", "Verinox", "Verinosaur" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Nymvolt",
		members = { "Nymvolt", "Ohmbolt", "Plasmoth" },
		tasks = {
			{ task = "Evolutions", value = "all", reward = 300 },
			{ task = "KnockOutOthers", value = 35, reward = 200 },
			{ task = "Experience", value = 20000, reward = 200 },
			{ task = "KnockOutEffective", value = 10, reward = 300 },
		},
	},
	{
		base = "Cicalute",
		members = { "Cicalute", "Violana" },
		tasks = {
			{ task = "Damage", value = 1000, reward = 200 },
			{ task = "Rally", value = 15, reward = 300 },
			{ task = "KnockOutEffective", value = 10, reward = 300 },
			{ task = "Levels", value = 15, reward = 200 },
		},
	},
	{
		base = "Goswing",
		members = { "Goswing", "Ganderveil" },
		tasks = {
			{ task = "Critical", value = 5, reward = 300 },
			{ task = "KnockOutOthers", value = 20, reward = 200 },
			{ task = "Experience", value = 15000, reward = 200 },
			{ task = "Rally", value = 10, reward = 300 },
		},
	},
	{
		base = "Banooh",
		members = { "Banooh", "Banokey" },
		tasks = {
			{ task = "Damage", value = 1500, reward = 300 },
			{ task = "KnockOutOthers", value = 20, reward = 300 },
			{ task = "Rally", value = 20, reward = 200 },
			{ task = "Levels", value = 15, reward = 200 },
		},
	},
	{
		base = "Spirwix",
		members = { "Spirwix", "Malevowax" },
		tasks = {
			{ task = "Burn", value = 5, reward = 300 },
			{ task = "KnockOutEffective", value = 10, reward = 200 },
			{ task = "Rally", value = 20, reward = 200 },
			{ task = "Levels", value = 15, reward = 300 },
		},
	},
	{
		base = "Grievestone",
		members = { "Grievestone", "Obelost" },
		tasks = {
			{ task = "Bond", value = "", reward = 300 },
			{ task = "KnockOutOthers", value = 20, reward = 200 },
			{ task = "Rally", value = 20, reward = 200 },
			{ task = "Experience", value = 15000, reward = 300 },
		},
	},
	{
		base = "Jimby",
		members = { "Jimby", "Piccolio" },
		tasks = {
			{ task = "Damage", value = 1300, reward = 300 },
			{ task = "KnockOutOthers", value = 20, reward = 300 },
			{ task = "Rally", value = 15, reward = 200 },
			{ task = "Experience", value = 12000, reward = 200 },
		},
	},
	{
		base = "Wassel",
		members = { "Wassel", "Borealisk" },
		tasks = {
			{ task = "KnockOutOthers", value = 20, reward = 300 },
			{ task = "Damage", value = 1000, reward = 200 },
			{ task = "Rally", value = 10, reward = 200 },
			{ task = "Levels", value = 25, reward = 300 },
		},
	},
	{
		base = "Snicle",
		members = { "Snicle", "Slivyce" },
		tasks = {
			{ task = "Levels", value = 15, reward = 200 },
			{ task = "Rally", value = 10, reward = 300 },
			{ task = "KnockOutEffective", value = 10, reward = 300 },
			{ task = "Damage", value = 1000, reward = 200 },
		},
	},
	{
		base = "Nukichi",
		members = { "Nukichi", "Dainuki" },
		tasks = {
			{ task = "Rally", value = 5, reward = 200 },
			{ task = "Damage", value = 1000, reward = 200 },
			{ task = "Levels", value = 15, reward = 300 },
			{ task = "Bond", value = "", reward = 300 },
		},
	},
	{
		base = "Terracolt",
		members = { "Terracolt", "Broncotta" },
		tasks = {
			{ task = "Rally", value = 5, reward = 200 },
			{ task = "KnockOutEffective", value = 10, reward = 300 },
			{ task = "Damage", value = 1000, reward = 300 },
			{ task = "Experience", value = 10000, reward = 200 },
		},
	},
	{
		base = "Duskit",
		members = { "Duskit" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Ikazune",
		members = { "Ikazune" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Protogon",
		members = { "Protogon" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Dakuda",
		members = { "Dakuda" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Cosmeleon",
		members = { "Cosmeleon" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Mutagon",
		members = { "Mutagon" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Cephalops",
		members = { "Cephalops" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "KnockOutOthers", value = 35, reward = 500 },
		},
	},
	{
		base = "Elephage",
		members = { "Elephage", "Phagenaut" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Glacadia",
		members = { "Glacadia" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Arceros",
		members = { "Arceros" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Novadeaus",
		members = { "Novadeaus" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 1000 },
		},
	},
	{
		base = "Morphezu",
		members = { "Morphezu" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 1000 },
		},
	},
	{
		base = "Behemoroth",
		members = { "Behemoroth" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 1000 },
		},
	},
	{
		base = "Leviatross",
		members = { "Leviatross" },
		tasks = {
			{ task = "Experience", value = 20000, reward = 1000 },
		},
	},
	{
		base = "Cosmiore",
		members = { "Cosmiore" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Solnecta",
		members = { "Solnecta" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "KnockOutOthers", value = 35, reward = 500 },
		},
	},
	{
		base = "Nymaurae",
		members = { "Nymaurae" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "KnockOutOthers", value = 35, reward = 500 },
		},
	},
	{
		base = "Nymesis",
		members = { "Nymesis" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "KnockOutOthers", value = 35, reward = 500 },
		},
	},
	{
		base = "Metronette",
		members = { "Metronette" },
		tasks = {
			{ task = "Capture", value = 1, reward = 1000 },
		},
	},
	{
		base = "Nevermare",
		members = { "Nevermare" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "KnockOutOthers", value = 35, reward = 500 },
		},
	},
	{
		base = "Gargolem",
		members = { "Gargolem" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Odoyaga",
		members = { "Odoyaga" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Wabalisc",
		members = { "Wabalisc" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Akhalos",
		members = { "Akhalos" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Celesting",
		members = { "Celesting" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 30000, reward = 500 },
		},
	},
	{
		base = "Mimask",
		members = { "Mimask" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
	{
		base = "Grimyuline",
		members = { "Grimyuline" },
		tasks = {
			{ task = "Capture", value = 1, reward = 500 },
			{ task = "Experience", value = 20000, reward = 500 },
		},
	},
}

MasteryData.BY_BASE = {}
for _, family in ipairs(MasteryData.FAMILIES) do
	MasteryData.BY_BASE[string.lower(family.base)] = family
	for _, member in ipairs(family.members) do
		MasteryData.BY_BASE[string.lower(member)] = family
	end
end

MasteryData.BASE_NAMES = {}
for _, family in ipairs(MasteryData.FAMILIES) do
	table.insert(MasteryData.BASE_NAMES, family.base)
end

function MasteryData.getFamily(name)
	if not name or name == "" then return nil end
	_G.MasteryData = MasteryData
if getgenv then
	getgenv().MasteryData = MasteryData
end

return { name = "mastery_data", MasteryData = MasteryData }.BY_BASE[string.lower(tostring(name))]
end

function MasteryData.formatTask(entry)
	local label = MasteryData.TASK_LABELS[entry.task] or entry.task
	local value = entry.value
	if value == nil or value == "" then
		return label
	end
	if value == "all" then
		return label .. " (all)"
	end
	local n = tonumber(value)
	if n then
		local formatted = tostring(n)
		formatted = formatted:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
		return label .. " (" .. formatted .. ")"
	end
	return label .. " (" .. tostring(value) .. ")"
end

function MasteryData.taskMode(task)
	if MasteryData.FIGHT_TASKS[task] then return "Fight" end
	if MasteryData.CAPTURE_TASKS[task] then return "Capture" end
	if MasteryData.RALLY_TASKS[task] then return "Rally" end
	if MasteryData.MANUAL_TASKS[task] then return "Manual" end
	return "Unknown"
end

_G.MasteryData = MasteryData
if getgenv then
	getgenv().MasteryData = MasteryData
end

return { name = "mastery_data", MasteryData = MasteryData }
