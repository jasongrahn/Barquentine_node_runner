# =============================================================================
# barquentine_data.R
# 
# DATA LAYER — Barquentine Jailbreak Chase App
# For learning readers: this file is the "database" of the application.
# All static data — map layout, encounter tables, loot — lives here as
# tidyverse tibbles. Nothing in this file changes during a session.
# Runtime state (current node, counters, loot log) lives in the server.
#
# Load this file at the top of app.R with: source("barquentine_data.R")
# =============================================================================

# Individual tidyverse component packages
# (load these instead of library(tidyverse) if the meta-package isn't installed)
library(dplyr)
library(tibble)
library(purrr)
library(tidyr)


# =============================================================================
# SECTION 1: NODE DATA
#
# Nodes are the waypoints on the flotilla map. Each node gets:
#   - Manual x/y coordinates to force the elongated diamond shape
#   - A short label (shown on the map)
#   - A longer description (shown in the encounter panel)
#
# MAP LAYOUT — 13 nodes, 3 routes:
#
#         [2]---[3]
#        /           \
#  [1]--[4]--[5]--[6]--[7]--[12]--[13]
#        \                  /
#         [8]--[9]--[10]--[11]
#
# Routes:
#   Short  (4 steps) : 1 → 2 → 3 → 12 → 13        upper arc
#   Medium (6 steps) : 1 → 4 → 5 → 6 → 7 → 12 → 13  center
#   Long   (8 steps) : 1 → 8 → 9 → 10 → 11 → 6 → 7 → 12 → 13  lower arc
#
# Nodes 6, 7, and 12 are CONVERGENCE POINTS where routes merge.
# If a gangway breaks near a convergence point, it gets dramatic fast.
# =============================================================================

nodes <- tribble(
    # roll_modifier: added to the raw d100 before bracket lookup (capped at 100).
    # Diagonal layout: Brig top-left → Manticore bottom-right.
    # Three routes fan out from the Brig and converge at the Manticore.
    # Upper route arcs high (y +10 to +8), middle spine descends gradually (y +6 to -2),
    # lower route arcs deep (y +2 to -10). All three routes use the full canvas
    # so the map fills the centre column without dead space.
    # Short path nodes (Watch Post, Upper Gun Deck) carry +20 — outer hull
    # exposure means every roll is on hard mode. All other nodes are 0.
    ~id,  ~label,              ~description,                                                         ~x,    ~y,    ~is_start, ~is_end,  ~roll_modifier,
    1,    "The Brig",          "The detention block deep in the flotilla's core. the Captain's parents are behind that door.",   0,    6,    TRUE,  FALSE,  0,
    2,    "Watch Post",        "A guard post on the upper outer hull. Exposed, but lightly staffed at odd hours.",               5,    12,   FALSE, FALSE,  20,
    3,    "Upper Gun Deck",    "Cannons on both sides. The passage between them is barely wide enough for two abreast.",        12,    11,   FALSE, FALSE,  20,
    4,    "Cargo Hold",        "Stacked military crates tower overhead. Dim lantern light. Easy to get lost in.",                5,    5,    FALSE, FALSE,  0,
    5,    "Mess Decks",        "The crew dining area. Smells of rations and pipe smoke. Often crowded.",                        10,    3,    FALSE, FALSE,  0,
    6,    "Armory Junction",   "Routes converge near the weapons stores. A bottleneck — and someone usually knows it.",         15,    1,    FALSE, FALSE,  0,
    7,    "Officer Quarters",  "Nicer than the rest of the ship. That's not a compliment — officers are light sleepers.",       19,   -1,    FALSE, FALSE,  0,
    8,    "Bilge Deck",        "Low, damp, and dark. The smell is unforgettable. Few patrols come down here willingly.",         4,    0,    FALSE, FALSE,  0,
    9,    "Chain Locker",      "Old anchor chains and coiled rigging fill every corner. Movement is slow.",                      9,   -4,    FALSE, FALSE,  0,
    10,   "Powder Magazine",   "Volatile cargo. Guards avoid lingering here. So should the party.",                             14,   -7,    FALSE, FALSE,  0,
    11,   "Aft Stores",        "The supply depot connecting lower decks to the upper hull. A merge point.",                     18,   -5,    FALSE, FALSE,  0,
    12,   "Final Approach",    "The outer docking ring is visible. Almost there. The air smells like the Astral Sea.",          22,   -3,    FALSE, FALSE,  0,
    13,   "The Manticore",     "Home. Freedom. Get there.",                                                                      25,   -6,    FALSE, TRUE,   0
)


# =============================================================================
# SECTION 2: EDGE DATA
#
# Edges define the gangways and passages connecting nodes.
# Each edge has a STATUS that can change during play:
#
#   "open"      = fully traversable; normal conditions
#   "difficult" = traversable but something is wrong (planks loose, fire, etc.)
#   "broken"    = collapsed or blocked; this path is GONE
#
# When a "Breaking Gangway" encounter fires, the GM will mark a forward
# edge as "broken" and the map will redraw with that edge visually severed.
#
# Edge labels are flavorful names that appear in encounter descriptions.
# =============================================================================

edges <- tribble(
    ~from, ~to,  ~route,    ~status,  ~edge_id,   ~label,
    
    # --- SHORT ROUTE (upper arc): 1 → 2 → 3 → 12 → 13 ---
    1,     2,    "short",   "open",   "E01",      "Upper Access Ladder",
    2,     3,    "short",   "open",   "E02",      "Hull Walkway North",
    3,     12,   "short",   "open",   "E03",      "Gun Deck Bridge",
    
    # --- MEDIUM ROUTE (center): 1 → 4 → 5 → 6 → 7 → 12 → 13 ---
    1,     4,    "medium",  "open",   "E04",      "Cargo Ramp",
    4,     5,    "medium",  "open",   "E05",      "Mess Corridor",
    5,     6,    "medium",  "open",   "E06",      "Mid-Ship Passage",
    # Edges E07 and E08 are SHARED between medium and long routes
    6,     7,    "shared",  "open",   "E07",      "Armory Corridor",
    7,     12,   "shared",  "open",   "E08",      "Officer's Bridge",
    
    # --- LONG ROUTE (lower arc): 1 → 8 → 9 → 10 → 11 → 6 → (shared) ---
    1,     8,    "long",    "open",   "E09",      "Bilge Access Hatch",
    8,     9,    "long",    "open",   "E10",      "Lower Chain Run",
    9,     10,   "long",    "open",   "E11",      "Magazine Passage",
    10,    11,   "long",    "open",   "E12",      "Aft Stores Access",
    11,    6,    "long",    "open",   "E13",      "Upper Merge Ramp",
    
    # --- LATERAL / CROSS EDGES ---
    #
    # Design principle (GD-1 + GD-2): A broken gangway should REDIRECT the party,
    # never trap them. Every node that could become a dead-end has at least one
    # lateral connection to an adjacent route. These are visible on the map so
    # players can plan around them before a crisis hits.
    #
    # Lateral edges are BIDIRECTIONAL — both directions listed explicitly.
    # The 'lateral' route tag distinguishes them from the three main routes.
    #
    # Narrative logic for each connection:
    #   Brig area    (x≈0-5):  Ships in the flotilla core are tightly nested.
    #                           Access ladders and maintenance hatches connect decks.
    #   Mid-flotilla (x≈5-13): The working decks of a warship always have
    #                           cross-passages for damage control and crew movement.
    #   Aft area     (x≈13-19): Convergence zone — routes are already merging here.
    
    # ── BRIG AREA: upper <-> middle, middle <-> lower ────────────────────────
    # Watch Post (2) <-> Cargo Hold (4): access ladder between upper hull and mid-deck
    2,     4,    "lateral", "open",   "E15",   "Upper Hull Ladder",
    4,     2,    "lateral", "open",   "E16",   "Upper Hull Ladder",
    # Cargo Hold (4) <-> Bilge Deck (8): main vertical shaft, always accessible
    4,     8,    "lateral", "open",   "E17",   "Bilge Access Shaft (down)",
    8,     4,    "lateral", "open",   "E18",   "Bilge Access Shaft (up)",
    
    # ── MID-FLOTILLA: upper <-> middle, middle <-> lower ─────────────────────
    # Upper Gun Deck (3) <-> Mess Decks (5): galley ladder, crew use it constantly
    3,     5,    "lateral", "open",   "E19",   "Galley Ladder",
    5,     3,    "lateral", "open",   "E20",   "Galley Ladder",
    # Mess Decks (5) <-> Chain Locker (9): damage-control hatch, rarely locked
    5,     9,    "lateral", "open",   "E21",   "Damage Control Hatch",
    9,     5,    "lateral", "open",   "E22",   "Damage Control Hatch",
    
    # ── CONVERGENCE ZONE: upper <-> middle, middle <-> lower ─────────────────
    # Armory Junction (6) is already a convergence point; add explicit lower link
    # Armory Junction (6) <-> Powder Magazine (10): adjacent compartments, same bulkhead
    6,     10,   "lateral", "open",   "E23",   "Magazine Access Hatch",
    10,    6,    "lateral", "open",   "E24",   "Magazine Access Hatch",
    # Officer Quarters (7) <-> Aft Stores (11): service passage between decks
    7,     11,   "lateral", "open",   "E25",   "Service Passage",
    11,    7,    "lateral", "open",   "E26",   "Service Passage",
    
    # --- FINAL SHARED APPROACH: all routes end here ---
    12,    13,   "shared",  "open",   "E14",   "Outer Docking Gangway"
)


# =============================================================================
# SECTION 3: LOOT TABLES
#
# Loot is tiered to match the d100 encounter brackets.
# The JETTISON mechanic removes items in this priority order:
#   1st: consumable tier (gold, potions, scrolls)
#   2nd: magic tier (very rare items)
#   Never jettisoned: jackpot items (session log records them permanently)
#
# When a loot result fires during play, the app draws randomly from the
# appropriate tier using slice_sample(n = 1).
# =============================================================================

# --- CONSUMABLE / GOLD TIER ---
# These are the "buffer" items absorbed first by jettison.
# Appropriate for a Giff military flotilla in the Astral Sea.

loot_consumable <- tribble(
    ~item_id, ~name,                         ~tier,        ~value_gp, ~rarity,    ~description,
    "C01",    "Astral Diamond Pouch (500gp)", "consumable", 500,       "mundane",  "A silk pouch of compressed astral diamonds — standard Giff military currency. Someone's weekly wages.",
    "C02",    "Astral Diamond Pouch (750gp)", "consumable", 750,       "mundane",  "Heavier than it looks. An officer's emergency fund, hidden under a loose deck plank.",
    "C03",    "Astral Diamond Pouch (1000gp)","consumable", 1000,      "mundane",  "A senior officer's reserve. The pouch is stamped with a rank insignia — not yours.",
    "C04",    "Potion of Greater Healing",    "consumable", 150,       "uncommon", "Restores 4d4+4 HP. Standard Giff field medic stock. Two of these exist on every ship by regulation.",
    "C05",    "Potion of Greater Healing",    "consumable", 150,       "uncommon", "A second one. Someone was well-stocked. Lucky.",
    "C06",    "Oil of Sharpness",             "consumable", 250,       "rare",     "Coats one weapon or 5 pieces of ammo. Grants +3 to attack and damage rolls for 1 hour. Smells faintly of ozone.",
    "C07",    "Dust of Disappearance",        "consumable", 300,       "uncommon", "A small leather pouch. When thrown, renders everything in a 10-foot radius invisible for 2d4 minutes.",
    "C08",    "Scroll of Teleportation Circle","consumable",750,       "rare",     "5th-level. Requires a known teleportation circle sigil. Does the Manticore have one scribed at port somewhere?",
    "C09",    "Scroll of Banishment",         "consumable", 500,       "rare",     "4th-level. One creature, DC 18 CHA save or sent to another plane for up to 1 minute. Extremely useful for a Warlord escort.",
    "C10",    "Scroll of Plane Shift",        "consumable", 750,       "rare",     "7th-level. One-way exit. Requires a tuning fork for the destination plane. If they have one — this is a nuclear option."
)

# --- MAGIC ITEM TIER (Very Rare) ---
# Jettisoned only after all consumables are gone.
# Thematically appropriate for a Giff military flotilla.

loot_magic <- tribble(
    ~item_id, ~name,                   ~tier,   ~rarity,      ~attunement, ~best_for,      ~description,
    "M01",    "Cloak of Displacement", "magic", "very rare",  TRUE,        "Any PC",       "Illusion projects a near-duplicate. Attackers have disadvantage on first attack each turn. Stops if you take damage until your next turn starts. Ideal for the Captain staying in the thick of it.",
    "M02",    "Helm of Telepathy",     "magic", "uncommon",   TRUE,        "Any PC",       "Cast Detect Thoughts at will. Send telepathic messages. A Giff intelligence officer's tool — and now it belongs to someone else.",
    "M03",    "Javelin of Lightning",  "magic", "uncommon",   FALSE,       "the Captain or Room","Once per dawn: throw it as a lightning bolt. Everything in a 5×120ft line makes a DC 13 DEX save or takes 4d6 lightning. The javelin lands at the far end.",
    "M04",    "Ring of Evasion",       "magic", "rare",       TRUE,        "Lumi or the Captain","3 charges. Use your reaction to turn a failed DEX save into a success. Recharges 1d3 charges at dawn.",
    "M05",    "Amulet of the Planes",  "magic", "very rare",  TRUE,        "Lumi (Cleric)","Cast Plane Shift once per day as an action. DC 15 INT check or land somewhere random on the target plane. The risk is the flavour — especially mid-chase.",
    "M06",    "The Warden's Argument", "magic", "very rare",  TRUE,        "the Captain (Giff)", "A +3 pistol. Once per day on a hit: deals 4d6 thunder damage as the arcane-charged round detonates on impact. Engraved: 'FOR THE KEEPING OF ORDER.' Build it as homebrew in D&D Beyond (see design notes)."
)

# --- JACKPOT TIER (Roll of exactly 1) ---
# Legendary or Artifact grade. GM rolls 1d3 or chooses.
# These are NEVER jettisoned — they're recorded permanently in the session log.

loot_jackpot <- tribble(
    ~item_id, ~name,                    ~tier,     ~rarity,     ~d3_roll, ~best_for,       ~gm_note,
    "J01",    "Deck of Many Things",    "jackpot", "artifact",  1,        "Whole party",   "22 cards of chaos. Each drawn card triggers a powerful and often catastrophic effect. Deeply thematic in the Astral Sea. Do you trust your players with this?",
    "J02",    "Staff of the Magi",      "jackpot", "legendary", 2,        "Lumi or Room",  "Absorb spells, 50 charges of arcane power, and the retributive strike on destruction. Risky to carry during a chase — if it detonates, it takes everything nearby with it.",
    "J03",    "Ioun Stone of Mastery",  "jackpot", "legendary", 3,        "Any PC",        "Proficiency bonus +1 indefinitely while orbiting your head. Quiet but staggeringly impactful at level 10/11. Probably pried from the hands of someone important."
)

# --- MASTER LOOT LOOKUP ---
# Single table used by the app to resolve loot results and manage the loot log.
# The 'jettison_priority' column controls order of removal: 1 goes first.

loot_master <- bind_rows(
    loot_consumable |> mutate(jettison_priority = 1, display_desc = description),
    loot_magic      |> mutate(jettison_priority = 2, value_gp = NA_real_,    display_desc = description),
    loot_jackpot    |> mutate(jettison_priority = NA_real_, value_gp = NA_real_, display_desc = gm_note)
) |>
    select(item_id, name, tier, rarity, jettison_priority, display_desc)


# =============================================================================
# SECTION 4: ENCOUNTER BRACKETS
#
# The d100 bracket system. Defines the tier for any given roll.
# Specific encounter events are in encounter_entries (Section 5).
#
# Key columns:
#   auto_fail          = counter ALWAYS increments, no player recourse (Flare only)
#   jettison_eligible  = can the party jettison to avoid the counter increment?
#   can_de_increment   = can a success on this bracket REDUCE the failed counter?
#   counter_on_flee    = does fleeing from this encounter increment the counter?
#   counter_on_loss    = does losing this encounter increment the counter?
# =============================================================================

encounter_brackets <- tribble(
    ~bracket_id, ~roll_min, ~roll_max, ~tier,          ~tier_label,        ~auto_fail, ~jettison_eligible, ~can_de_increment, ~counter_on_flee, ~counter_on_loss,
    
    # Roll 1: The jackpot. One outcome only.
    "T1",  1,   1,   "jackpot",      "✦ JACKPOT",        FALSE, FALSE, FALSE, FALSE, FALSE,
    
    # Rolls 2–12: Significant reward, no threat.
    "T2",  2,   12,  "windfall",     "★ WINDFALL",        FALSE, FALSE, FALSE, FALSE, FALSE,
    
    # Rolls 13–27: Minor reward, no threat.
    "T3",  13,  27,  "fortunate",    "◈ FORTUNATE",       FALSE, FALSE, FALSE, FALSE, FALSE,
    
    # Rolls 28–48: Skill challenge or social encounter. No loot, but success
    # can de-increment the failed counter (once per session, see server logic).
    "T4",  28,  48,  "neutral",      "◇ NEUTRAL",         FALSE, FALSE, TRUE,  FALSE, FALSE,
    
    # Rolls 49–67: Manageable combat. Counter increments only if party flees.
    "T5",  49,  67,  "dangerous",    "⚔ DANGEROUS",       FALSE, TRUE,  FALSE, TRUE,  TRUE,
    
    # Rolls 68–84: Hard combat or major environmental hazard.
    "T6",  68,  84,  "dire",         "☠ DIRE",             FALSE, TRUE,  FALSE, TRUE,  TRUE,
    
    # Rolls 85–94: Brutal encounter. Jettison eligible — this is where it costs.
    "T7",  85,  94,  "overwhelming", "⚡ OVERWHELMING",    FALSE, TRUE,  FALSE, TRUE,  TRUE,
    
    # Rolls 95–99: Signal flare. Automatic counter increment AND forward edge
    # breaks. Two punishments at once. Undo disabled. No jettison possible.
    "T8",  95,  99,  "flare",        "🔴 FLARE — EXPOSED",  TRUE,  FALSE, FALSE, FALSE, FALSE,
    
    # Roll 100: A parent stays behind to buy time. First occurrence: one parent
    # is lost. Second occurrence: the other parent is lost. Both gone = the
    # rescue fails even if the party reaches the Manticore. Undo disabled.
    "T9",  100, 100, "sacrifice",    "💀 SACRIFICE",         TRUE,  FALSE, FALSE, FALSE, FALSE
)


# =============================================================================
# SECTION 5: ENCOUNTER ENTRIES
#
# Specific narrative events within each tier. The app picks one at random
# using slice_sample(n = 1) after the bracket is matched.
#
# 'loot_tier' tells the app which loot table to draw from when this encounter
# fires a reward. NA means no loot reward.
#
# 'gangway_break' = TRUE flags encounters that should trigger the edge-status
# update prompt in the UI (GM selects which forward edge breaks).
#
# ⚠ STAT BLOCK PENDING:
# Dangerous, Dire, and Overwhelming entries are marked [PENDING STAT BLOCK].
# Once stat blocks are supplied for the following NPCs, replace the
# mechanical_note placeholder text:
#
#   Priority 1 (needed for combat encounters):
#     - Giff Shipmate
#     - Giff Shock Trooper  
#     - Giff Warlord (or highest-rank Giff officer available)
#     - Hadozee Shipmate
#     - Plasmoid Scout
#
#   Priority 2 (needed for social/bribe encounters):
#     - Mercane
# =============================================================================

encounter_entries <- tribble(
    ~entry_id, ~bracket_id, ~title,                         ~loot_tier,    ~gangway_break, ~narrative,                                                                                                                                                            ~mechanical_note,
    
    # ── JACKPOT ─────────────────────────────────────────────────────────────────
    "EJ1", "T1",
    "Fortune Favours the Bold",
    "jackpot", FALSE,
    "Your boot catches on something heavy wedged behind a bulkhead. A locked strongbox. The seal stamped into the lid belongs to someone very important on this flotilla.",
    "GM rolls 1d3 and consults loot_jackpot table. Award that item.",
    
    # ── WINDFALL ────────────────────────────────────────────────────────────────
    "EW1", "T2",
    "The Warden's Cache",
    "magic", FALSE,
    "A hidden panel behind a duty roster, painted the same grey as the wall. Someone's been skimming the armoury for years. Their loss.",
    "Draw randomly from loot_magic table.",
    
    "EW2", "T2",
    "Dead Officer's Effects",
    "magic", FALSE,
    "A sealed crate stencilled with a name and a thick black X through it. The estate apparently never collected.",
    "Draw randomly from loot_magic table.",
    
    "EW3", "T2",
    "The Armoury Was Unlocked",
    "magic", FALSE,
    "The armoury hatch hangs open. The duty log hasn't been signed in six hours. Not your problem to report.",
    "Draw randomly from loot_magic table.",
    
    # ── FORTUNATE ───────────────────────────────────────────────────────────────
    "EF1", "T3",
    "Paymaster's Satchel",
    "consumable", FALSE,
    "A leather satchel hanging on a hook beside a bunk. Whoever left it behind is having a very bad day.",
    "Draw randomly from loot_consumable table.",
    
    "EF2", "T3",
    "Unmanned Medic Station",
    "consumable", FALSE,
    "A first aid post between two storage alcoves. Standard military stock, unsupervised.",
    "Draw randomly from loot_consumable table.",
    
    "EF3", "T3",
    "The Maintenance Shortcut",
    "consumable", FALSE,
    "A maintenance hatch no one uses anymore — the mechanism is stiff but it opens. The passage beyond cuts two decks.",
    "Draw randomly from loot_consumable table. This shortcut does NOT reduce the steps counter but may influence narrative.",
    
    "EF4", "T3",
    "A Friendly Face",
    "consumable", FALSE,
    "A young conscript rounds the corner, recognises the Captain, and stops dead. A long moment. Then they jerk their chin toward a clearer corridor and look the other way.",
    "Draw randomly from loot_consumable table. The conscript doesn't follow.",
    
    # ── NEUTRAL ─────────────────────────────────────────────────────────────────
    # When a Neutral result fires: show GM a success/fail toggle after the skill
    # challenge resolves. If success AND failed_counter > 0 AND de_increment not
    # yet used this session: show the recovery button.
    "EN1", "T4",
    "The Checkpoint",
    NA, FALSE,
    "Two guards at a corridor junction. They haven't raised the alarm — yet. They're watching you decide what to do next.",
    "Skill challenge. Deception DC 14, Persuasion DC 16, or Intimidation DC 15 (Lumi's Necrotic Shroud grants advantage on Intimidation). Failure: guards alert, but party is not yet stopped.",
    
    "EN2", "T4",
    "The Suspicious Crewmember",
    NA, FALSE,
    "A Giff rating leans against the wall with his arms crossed. He's seen you. He's deciding.",
    "Skill challenge. Persuasion DC 13, Deception DC 15, or Stealth DC 14 to slip past while he's distracted. Failure: he shouts, but it takes a round to be heard.",
    
    "EN3", "T4",
    "The Locked Hatch",
    NA, FALSE,
    "The way forward is sealed with a mechanism that hasn't been oiled in years.",
    "Thieves' Tools DC 14, Athletics DC 16 (force it — loud), or Arcana DC 13 (bypass with magic — Room or Lumi). Failure: takes time, costs nothing mechanically, but the GM may narrate patrols drawing closer.",
    
    "EN4", "T4",
    "The Bystander",
    NA, FALSE,
    "A civilian contractor — not a soldier — sees the party from across a loading bay. Not armed. Very scared.",
    "Roleplay-forward. Deception or Persuasion DC 12 to calm them. Failure: they run, but don't know where to report or to whom — no immediate alarm, but the GM may use this later.",
    
    # ── DANGEROUS ───────────────────────────────────────────────────────────────
    #
    # Giff Shipmate:    CR 3 | AC 12 | HP 75 (10d8+30) | STR+4 DEX+2 CON+3
    # Hadozee Shipmate: CR 1/8 | AC 12 | HP 9 (2d8) | DEX+2 WIS+2 | climb 30ft
    #                   ⚠ GD-1 NOTE: CR 1/8 is trivial for this party. Treat the
    #                   Hadozee encounter as SOCIAL-FIRST. If it goes to combat,
    #                   the party wins automatically in 1 round — but it still
    #                   costs the step. Scale to 6+ Hadozee if you want real combat.
    # Plasmoid Warrior: CR 3 | AC 16 (natural+shield) | HP 71 (11d8+22)
    #                   STR+3 DEX+2 CON+2 | Skills: Athletics+5 Stealth+4
    #                   Resistances: Acid, Poison | Darkvision 60ft
    #                   NOTE: Plasmoid Scout does not exist in the bestiary.
    #                   Plasmoid Warrior is substituted. Stealth+4 supports the
    #                   "evasive informant" narrative. Consult D&D Beyond for
    #                   full Actions block (Pseudopod, Spellcasting if any).
    
    "ED1", "T5",
    "Shore Patrol",
    NA, FALSE,
    "A four-soldier patrol rounds the corner at a jog — standard sweep, but they spot you the moment you spot them.",
    "Giff Shipmate x4 | AC 12, HP 75 each, CR 3. STR+4 makes grapple a real threat. Total encounter CR ~9 — manageable but not trivial. Lumi's Hold Person or Necrotic Shroud fear aura reduces action economy pressure. the Captain's Warlock blasts at range. Room's Druid toolkit offers crowd control. Consult D&D Beyond for Shipmate Actions block. Fleeing increments failed counter.",
    
    "ED2", "T5",
    "The Deserters",
    NA, FALSE,
    "Two Giff conscripts are huddled at the far end of the passage, packs on their backs, clearly going somewhere they haven't been authorised to go. They freeze when they see you. You freeze when you see them.",
    "Giff Shipmate x2 | AC 12, HP 75 each, CR 3. SOCIAL ENCOUNTER FIRST: mutual interest in not being seen — both groups are where they shouldn't be. Persuasion DC 11 or simple acknowledgement (they nod, you nod, everyone moves on). If combat: standard Shipmate stats apply. Their Passive Perception is only 11 — they almost certainly didn't get a clear look at faces. Fleeing increments counter.",
    
    "ED3", "T5",
    "The Informant",
    NA, FALSE,
    "Something pale and translucent is pressed against the wall in the shadow of a hanging cargo net. A Plasmoid. It's already seen you. It's reaching for something.",
    "Plasmoid Warrior x1 | AC 16 (natural armor + shield), HP 71, CR 3. STR+3, Stealth+4, Resistances: Acid and Poison. Darkvision 60ft — it can see in the dark better than the party can hide. Priority target: if it escapes combat (uses Stealth to disengage), add +15 to the next encounter roll — it has reported the party's position. AC 16 means this takes a few rounds. Consult D&D Beyond for full Actions block. Fleeing increments counter.",
    
    # ── DIRE ────────────────────────────────────────────────────────────────────
    #
    # Giff Shock Trooper:     CR 6 | AC 18 (plate) | HP 93 | STR+5 CON+4
    #                         Saves: STR+8 CON+7 WIS+4 | Passive Perception 14
    #
    # Mercane:                CR 5 | AC 13 (mage armor) | HP 75 | INT+4 WIS+3
    #                         Saves: INT+7 WIS+6 CHA+5 | Telepathy 60ft
    #                         Large Celestial, Lawful Neutral opportunist
    #
    # Githyanki Xenomancer:   CR 9 | AC 14 | HP 157 (21d8+63)
    #                         DEX+4 CON+3 INT+2 WIS+4 | Saves: DEX+8 CON+7 WIS+8
    #                         Skills: Animal Handling+8 Nature+6 Perception+8 Survival+8
    #                         Passive Perception 18 — almost impossible to Stealth past
    #                         Spellcasting (WIS DC 16): forcecage, dominate monster,
    #                         telekinesis, plane shift (1/day each)
    #                         Astral Step: teleport 30ft bonus action (recharge 4-6)
    #                         Multiattack: 3x Staff (+6, 1d6+2 + 4d6 psychic) OR
    #                         3x Telekinetic Bolt (+8, 3d10+4 force, range 60ft)
    #                         NOTE: forcecage removes one PC from chase entirely.
    #                         If Lumi uses the Scroll of Plane Shift to escape it,
    #                         that scroll is consumed AND Lumi exits the chase.
    #                         This is the encounter with the highest single-PC
    #                         consequence potential in the entire table.
    
    "EDI1", "T6",
    "The Sergeant",
    NA, FALSE,
    "A Shock Trooper in full kit steps from a doorway, two shipmates flanking him. He doesn't shout. He just says: 'You there. Stop.'",
    "Giff Shock Trooper x1 (CR 6) + Giff Shipmate x2 (CR 3 each) | Effective ~CR 9. AC 18 plate is hard to crack; HP 93; STR+5 grapple threat. Passive Perception 14 — Stealth approaches require DC 15+. Lumi's Necrotic Shroud Frightened condition is the key tool: a frightened Trooper cannot willingly move toward the source, neutralising its melee threat entirely. Focus the Trooper first; Shipmates fold quickly. Consult D&D Beyond for Trooper Actions. Fleeing or losing increments counter.",
    
    "EDI2", "T6",
    "The Contractor",
    NA, FALSE,
    "You smell ozone before you see it. A figure in a grey travelling coat stands in the centre of the corridor, staff planted on the deck, watching you with eyes that have already calculated three outcomes. 'The Captain,' it says — and the word arrives in your skull before its mouth moves. 'I was told you might come this way.'",
    "Githyanki Xenomancer x1 | AC 14, HP 157, CR 9. Passive Perception 18 — no Stealth approach works. Astral Step (teleport 30ft, bonus action, recharge 4-6) makes it nearly impossible to pin down. CRITICAL THREAT: forcecage (1/day, DC 16 WIS or INT save) removes one PC from the chase — no damage, just gone. Telekinesis can hurl a PC or heavy object as an action. Bribe/negotiate option: the Xenomancer is a contractor, not loyal. A compelling offer (500gp + information about who hired them) lets the party pass. Refusal: it does NOT pursue — it casts forcecage on the last PC in line and lets the flotilla guards do the rest. Fleeing or losing increments counter.",
    
    "EDI3", "T6",
    "The Broker",
    NA, FALSE,
    "A Mercane in a grey travelling coat leans against the wall with his hands in his pockets. 'I know exactly who you are,' he says pleasantly. 'And I know where you're going. Let's discuss the toll.'",
    "Mercane x1 | AC 13, HP 75, CR 5. Insight+9 sees through weak Deception instantly. Telepathy 60ft: it opens the negotiation in the party's minds before anyone speaks. Bribe: 500gp from loot OR one consumable item (player choice). Refusal triggers combat — INT+4, likely spell save DC 15; consult D&D Beyond for spell list. Note: Mercane are Lawful Neutral opportunists, not Giff loyalists — a creative counteroffer (future favour, information) may work. Fleeing increments counter.",
    
    "EDI4", "T6",
    "The Breaking Gangway",
    NA, TRUE,
    "The gangway ahead groans under the weight of a patrol crossing it from the other side. Both groups see each other. Then, slowly, the boards begin to splinter.",
    "GANGWAY BREAK: Mark the forward edge as BROKEN in the edge status panel. Party must reroute from current node. If any PC was mid-crossing when it breaks: Athletics DC 14 or take 2d6 bludgeoning damage and land prone. The patrol on the other side: Giff Shipmate x3 — they cannot cross either, but they will raise the alarm (treat as Flare narrative without the automatic counter increment; the break buys chaos, not safety). Failed counter still increments unless jettison is used.",
    
    # ── OVERWHELMING ────────────────────────────────────────────────────────────
    #
    # Giff Warlord: CR 10 | AC 17 (half plate) | HP 178 (21d8+84)
    #               STR+6 DEX+2 CON+4 INT+2 WIS+2 CHA+4
    #               Saves: STR+10 DEX+6 CON+8 WIS+6
    #               Skills: Athletics+10 Insight+6 Intimidation+12
    #               Passive Perception 12 | CR 10 = effectively a boss fight
    #               Consult D&D Beyond for legendary actions / full abilities.
    #               178 HP with STR+10 is a prolonged, brutal fight even for
    #               this party. Room's Wild Shape HP pool is the correct tank.
    
    "EOW1", "T7",
    "The Warlord's Escort",
    NA, FALSE,
    "The corridor opens into a formal passage. Eight soldiers in parade formation. Behind them, a figure with gold braid on their collar who has not yet drawn a weapon.",
    "Giff Warlord x1 (CR 10) + Giff Shock Trooper x2 (CR 6 each) | Effective CR 13+. The Warlord alone is a serious fight: HP 178, AC 17, STR+10, CHA+4 (Intimidation+12 — may frighten PCs on its own). Target Room's Wild Shape and concentration spells first. The Warlord's CON save +8 makes Lumi's concentration-break spells less reliable. Consult D&D Beyond for Warlord legendary actions — this is the encounter that should feel nearly impossible to fight through. Near-certain jettison or flee. Counter increments on flee or loss.",
    
    "EOW2", "T7",
    "Converging Squads",
    NA, FALSE,
    "Whistles from both ends of the corridor. Running boots. The mechanical click of hammers being drawn back in the dark.",
    "Giff Shipmate x4 from one direction + Giff Shock Trooper x2 from the other | The action economy is the encounter — 6 enemies across 2 initiative groups, attacking from front and rear. Total HP pool ~450. No single PC ability resolves this cleanly. Even Room's best AoE shape requires a turn to set up. This is the encounter designed to force a jettison or flee decision. If players insist on fighting: narrate freely, but the counter increments regardless of outcome given the impossible odds. Fleeing or losing increments counter.",
    
    "EOW3", "T7",
    "The Fortified Chokepoint",
    NA, FALSE,
    "Someone anticipated this route. A makeshift barricade of crates and chain. Three shooters behind it. And behind the party: a second door, now locked.",
    "Giff Shock Trooper x3 behind half cover (+2 AC, so effective AC 20) | HP 93 each, total ~279 HP. Half cover also grants +2 to DEX saves — the Captain's AoE blasts are less effective. Trooper Athletics+8 means the barricade can be vaulted — the real question is whether anyone survives the opportunity attacks. Room's Wild Shape as a tank to absorb the crossing is the right call. Lumi's Necrotic Shroud fear aura: if Troopers fail WIS saves (DC likely 14-15 for Fallen Aasimar), they cannot approach the barricade from their side — but they can still shoot. Consult D&D Beyond for Shock Trooper ranged attack options. Counter increments on flee or loss.",
    
    # ── FLARE ───────────────────────────────────────────────────────────────────
    # No player choice. No jettison. Counter always increments.
    # Undo button disabled after this result fires (enforced in server logic).
    "EFL1", "T8",
    "FLARE — The Sky Lights Up",
    NA, FALSE,
    "A crack like a cannon shot, then a bloom of red light climbing above the hull. Someone has fired a signal flare. Every soul on this flotilla now knows exactly where you are. Behind you, you hear the groan of a gangway giving way — the route you came from is gone.",
    "AUTOMATIC: Failed counter increments. Forward edge from current node is broken. Both effects fire simultaneously. No recourse. Undo disabled. No jettison possible.",
    
    "EFL2", "T8",
    "FLARE — Called It In",
    NA, FALSE,
    "A whistle. A flare pistol raised. A heartbeat — and then the whole deck is burning red. Guards are already moving from three directions. The gangway ahead splinters under a boot heel — someone made sure you couldn't run.",
    "AUTOMATIC: Failed counter increments. Forward edge from current node is broken. Both effects fire simultaneously. No recourse. Undo disabled. No jettison possible.",
    
    "EFL3", "T8",
    "FLARE — Spotted from the Crow's Nest",
    NA, FALSE,
    "A lookout on a ship two tiers above fires a signal flare straight down. Your position is lit. The whole flotilla knows. Charges blow somewhere behind the gangway — the passage seals with a sound like a door closing on the world.",
    "AUTOMATIC: Failed counter increments. Forward edge from current node is broken. Both effects fire simultaneously. No recourse. Undo disabled. No jettison possible.",
    
    # ── SACRIFICE (roll exactly 100) ────────────────────────────────────────────
    # First 100: one parent stays behind. Second 100: the other parent stays.
    # If both parents are lost, the escape succeeds but the rescue fails.
    # These are written to be read aloud exactly as they appear.
    
    "ESC1", "T9",
    "SACRIFICE — Alistair Stays",
    NA, FALSE,
    "Alistair stops walking. He takes Victoria's hand, says something low that you can't hear, and then turns back toward the sound of boots.",
    "AUTOMATIC: Alistair is lost. parents_remaining decrements to 1. Undo disabled. If parents_remaining reaches 0, the rescue fails.",
    
    "ESC2", "T9",
    "SACRIFICE — Victoria Stays",
    NA, FALSE,
    "Victoria steps to the side of the corridor and sets her back against the wall, arms folded. 'I know this ship,' she says quietly. 'Better than they do. I'll buy you what I can.' Her eyes find the Captain's for exactly one second. Then she looks away.",
    "AUTOMATIC: Victoria is lost. parents_remaining decrements to 1. Undo disabled. If parents_remaining reaches 0, the rescue fails.",
    
    "ESC3", "T9",
    "SACRIFICE — One of Them Stays",
    NA, FALSE,
    "There's no argument. No hesitation. One of them simply stops, turns, and stands between you and what's coming.",
    "AUTOMATIC: One parent is lost (GM chooses which). parents_remaining decrements. Undo disabled. If parents_remaining reaches 0, the rescue fails."
)


# =============================================================================
# SECTION 6: HELPER FUNCTIONS
#
# Small utility functions used by the app server to query the data tables.
# Keeping them here means the server file stays clean.
# =============================================================================

# --- get_bracket() ---
# Given a d100 roll (1–100), return the matching row from encounter_brackets.
# Returns a 1-row tibble. Used by the server to resolve any roll.

get_bracket <- function(roll) {
    encounter_brackets |>
        filter(roll >= roll_min, roll <= roll_max)
}

# --- get_encounter() ---
# Given a bracket_id, return one random encounter entry from that bracket.
# slice_sample(n = 1) is the tidyverse equivalent of sample().
#
# ⚠ IMPORTANT: we rename the parameter to 'bid' to avoid a dplyr
# variable-shadowing trap. If the parameter and column share the same
# name (bracket_id == bracket_id), dplyr compares the column to itself
# — always TRUE — and returns a random row from the entire table.
# The .env$ prefix is the alternative fix, but renaming is clearer.

get_encounter <- function(bid) {
    encounter_entries |>
        filter(bracket_id == bid) |>
        slice_sample(n = 1)
}

# --- get_loot() ---
# Given a loot tier string ("consumable", "magic", "jackpot"),
# return one random item from that tier.
#
# ⚠ Same shadowing fix: parameter renamed to 'loot_tier' so
# filter(tier == loot_tier) correctly compares column to parameter.

get_loot <- function(loot_tier) {
    loot_master |>
        filter(tier == loot_tier) |>
        slice_sample(n = 1)
}

# --- get_node() ---
# Given a node id integer, return that node's full row.

get_node <- function(node_id) {
    nodes |> filter(id == node_id)
}

# --- get_forward_edges() ---
# Given a current node id and the current edge status tibble,
# return all OPEN edges leading forward from that node.
# 'current_edges' is the reactive edges tibble from the server
# (may have updated statuses mid-session).

get_forward_edges <- function(current_node_id, current_edges) {
    current_edges |>
        filter(from == current_node_id, status != "broken")
}

# --- resolve_jettison() ---
# Given the current loot log (a tibble subset of loot_master),
# return which items are removed under the half-haul jettison rule:
#   - Consumables are removed before magic items
#   - Minimum of 1 item removed regardless of log size
#   - Maximum of ceiling(n / 2) items removed
#
# Returns a list with two elements:
#   $removed  = tibble of items being jettisoned
#   $kept     = tibble of items the party retains

resolve_jettison <- function(loot_log) {
    # Sort by jettison priority (consumables = 1, magic = 2, jackpot = NA/never)
    # NA priority items (jackpot) are never removed
    eligible <- loot_log |>
        filter(!is.na(jettison_priority)) |>
        arrange(jettison_priority)
    
    jackpot_items <- loot_log |>
        filter(is.na(jettison_priority))
    
    n_eligible <- nrow(eligible)
    
    if (n_eligible == 0) {
        # Nothing to jettison — no free pass available
        return(list(removed = tibble(), kept = loot_log, nothing_to_jettison = TRUE))
    }
    
    # Calculate how many to remove: at least 1, at most ceiling(n/2)
    n_remove <- max(1, ceiling(n_eligible / 2))
    
    removed <- eligible |> slice_head(n = n_remove)
    kept    <- bind_rows(eligible |> slice_tail(n = n_eligible - n_remove), jackpot_items)
    
    list(removed = removed, kept = kept, nothing_to_jettison = FALSE)
}


# =============================================================================
# SECTION 7: SESSION CONFIGURATION DEFAULTS
#
# These values populate the pre-session config panel in the app.
# The GM can adjust them before starting. They're stored here as named
# constants so the app has sensible defaults on launch.
# =============================================================================

SESSION_CONFIG_DEFAULTS <- list(
    max_failed_encounters = 4,    # Party overwhelmed after 4 failures (locked)
    max_total_steps       = 10,   # Party cut off after 10 steps (locked)
    starting_node         = 1,    # Always the Brig
    ending_node           = 13    # Always the Manticore
)


# =============================================================================
# SECTION 8: QUICK VALIDATION (runs on source)
#
# When this file is sourced, these checks confirm the data is internally
# consistent. Errors here surface problems before the session, not during.
# =============================================================================

# Check: all edge node references exist in the nodes table
stopifnot(
    "Edge 'from' references missing nodes" = all(edges$from %in% nodes$id),
    "Edge 'to' references missing nodes"   = all(edges$to   %in% nodes$id)
)

# Check: encounter brackets cover 1–100 with no gaps or overlaps
all_rolls <- map2(
    encounter_brackets$roll_min,
    encounter_brackets$roll_max,
    ~ .x:.y
) |> unlist()

stopifnot(
    "Encounter brackets do not cover 1–100 completely" = length(all_rolls) == 100,
    "Encounter brackets contain duplicate roll values"  = length(unique(all_rolls)) == 100
)

# Check: every encounter entry references a valid bracket
stopifnot(
    "Encounter entry references unknown bracket_id" =
        all(encounter_entries$bracket_id %in% encounter_brackets$bracket_id)
)

message("✓ barquentine_data.R loaded successfully. All validation checks passed.")