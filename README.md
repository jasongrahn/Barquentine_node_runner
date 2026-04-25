# BARQUENTINE JAILBREAK
### *The Manticore Must Fly*

> A GM-run Shiny app for resolving a high-stakes D&D chase through a Giff military flotilla in the Astral Sea — live, at the table, with your players watching the map.

---

## What Is This?

Your party just broke the Captain's parents out of the brig. The Manticore — their ship, their ticket out — is docked at the far end of the flotilla. Seventeen gangways, three routes, and every guard on the ship now knows you're moving.

This app runs that chase.

The GM clicks nodes on a live interactive map. Players watch the path light up. The d100 hits the table. An encounter card appears. Sometimes it's loot. Sometimes it's a Giff Warlord and four Shock Troopers. Sometimes it's a signal flare and a gangway collapsing behind them.

No prep notebooks. No post-it counters. Just the map, the roll, and the encounter.

---

## The Map

```
         [Watch Post]──[Upper Gun Deck]
        /                              \
[The Brig]──[Cargo Hold]──[Mess Decks]──[Armory Jct]──[Officer Qtrs]──[Final Approach]──[The Manticore]
        \                                             /
         [Bilge Deck]──[Chain Locker]──[Powder Mag]──[Aft Stores]
```

Three routes, different risk profiles:

| Route | Length | Danger |
|-------|--------|--------|
| **Short** — upper arc via Watch Post | 4 steps | +20 roll modifier on exposed nodes (outer hull, guards everywhere) |
| **Medium** — through Cargo Hold and Mess Decks | 6 steps | Balanced |
| **Long** — through the bilge, chains, and powder magazine | 8 steps | Slow, but guards hate it down there |

Lateral connections stitch the routes together. When a gangway breaks, there's usually another way — usually.

---

## The Encounter System

Every node costs a d100 roll. The GM enters the number; the app resolves the bracket and draws a random encounter from that tier.

| Roll | Tier | What Happens |
|------|------|--------------|
| **1** | ✦ JACKPOT | Legendary loot. *Deck of Many Things. Staff of the Magi.* |
| **2–12** | ★ WINDFALL | Magic item. Someone's hidden armoury cache. |
| **13–27** | ◈ FORTUNATE | Consumables. A deserter looks the other way. |
| **28–48** | ◇ NEUTRAL | Skill challenge. Succeed and claw back a failure counter. |
| **49–67** | ⚔ DANGEROUS | Combat. Giff Shipmates, a Plasmoid informant. Winnable. |
| **68–84** | ☠ DIRE | Hard. Shock Troopers. A Githyanki Xenomancer with *forcecage*. A Mercane who wants a toll. |
| **85–94** | ⚡ OVERWHELMING | The Warlord. Converging squads. A fortified chokepoint with three shooters. |
| **95–99** | 🔴 FLARE | Automatic failure. Gangway destroyed. Undo disabled. No recourse. |
| **100** | 💀 SACRIFICE | A parent stays behind. *Alistair. Victoria.* One or both of them bought you this second. |

**Exposed nodes** (Watch Post, Upper Gun Deck) add +20 to every roll before bracket lookup. The short route is fast. The short route is punishing.

---

## How a Turn Works

1. **GM clicks a node** on the map. It highlights. The roll input appears.
2. **GM enters the d100 result.** Confirm roll.
3. **The encounter card appears** — tier, title, read-aloud narrative, and GM mechanical notes (stat blocks, DCs, bribe thresholds).
4. **The party resolves the encounter.** Combat, roleplay, skill check — whatever the tier demands.
5. **If it goes badly**, the failed counter ticks. Players can *jettison* half their loot to absorb one failure — consumables go first, magic items second, jackpot items never.
6. **The party moves.** Even a failed encounter is progress. Fail-forward design: the counter ticks, but the node is crossed.
7. **The map redraws.** New node lit gold. Available paths in blue. Broken gangways in red, marked with ✕.

---

## End States

| Outcome | Condition |
|---------|-----------|
| 🚀 **The Manticore Flies** | Reached node 13 with at least one parent alive |
| 🚀 **Flies Alone** | Reached node 13 but both parents were lost to Sacrifice rolls |
| 💀 **Nothing Left to Save** | Both parents sacrificed before reaching the Manticore |
| ⛓ **Overwhelmed** | Failed encounter counter hit 4 |
| 🚧 **Cut Off** | Step counter hit 10 |
| 🕸 **No Way Forward** | All forward gangways broken — no valid path remains |

---

## Key Mechanics

**Failed Encounter Counter** — tracks how many encounters went badly. At 4, it's over. Jettison can absorb one failure per encounter (costs half the loot log). One Neutral success per session can claw one back.

**Gangway Break** — certain Dire encounters and every Flare result destroy a forward edge. The map updates live. Players can see the path narrowing.

**Sacrifice (roll 100)** — each parent gets one entry. First 100: Alistair or Victoria stays behind. Second 100: the other one does. If both are gone before the Manticore is reached, the rescue fails even if the party escapes.

**Jettison** — on any jettison-eligible bracket, the party can throw half the haul overboard to cancel the counter increment. Consumables are removed first. Magic items second. Jackpot items (legendary, artifact) are never eligible — they're logged permanently regardless.

**Undo** — one-step undo button for GM mistakes. Disabled permanently after any Flare or Sacrifice result. The flare already fired. That parent already made their choice.

**Save / Load** — full session state exports as a timestamped JSON file. Load it back at the next session to resume exactly where you left off.

---

## Running It

**Requirements:** R with the following packages:

```r
install.packages(c("shiny", "dplyr", "tibble", "purrr", "tidyr",
                   "jsonlite", "plotly", "ggplot2"))
```

**Launch:**

```r
shiny::runApp("path/to/barquentine_node_runner/")
```

Or open `app.R` in RStudio and click **Run App**.

The chase begins immediately. No config screen. Starting node is the Brig. Ending node is the Manticore. Default limits: 4 failed encounters, 10 total steps.

To change the limits, edit `SESSION_CONFIG_DEFAULTS` in `barquentine_data.R` before launching.

---

## File Structure

```
barquentine_node_runner/
├── app.R                  # UI layout + server logic (Shiny entry point)
├── barquentine_data.R     # All static data: nodes, edges, encounters, loot tables
└── barquentine_map.R      # Map rendering and click resolution (ggplot2 + plotly)
```

`barquentine_data.R` is the "database." Everything the app knows about the flotilla — every node coordinate, every gangway, every encounter narrative, every loot item — lives there as plain R tibbles. No external database, no files to manage.

The data layer validates itself on load: stopifnot checks confirm that all edge references point to real nodes, and that the encounter brackets cover 1–100 with no gaps or overlaps.

---

## Loot

Found items accumulate in the loot log during the session. Jettisoning removes the lowest-priority items first:

- **Consumables** (astral diamonds, healing potions, spell scrolls) — removed first
- **Magic items** (Cloak of Displacement, Ring of Evasion, *The Warden's Argument* +3 pistol) — removed second
- **Jackpot items** (Deck of Many Things, Staff of the Magi, Ioun Stone of Mastery) — never removed

---

## Setting Context

This is written for a specific D&D 5e campaign using the *Spelljammer* setting. The Giff are a race of hippo-headed mercenaries obsessed with firearms and military protocol. The flotilla is their warship. The party includes:

- **The Captain** — Giff Warlock, whose parents are the ones in the brig
- **Lumi** — Fallen Aasimar Cleric (Necrotic Shroud = free Frightened aura in combat)
- **Room** — Druid with Wild Shape HP pool as the party's tank

The encounter mechanical notes are written with this party in mind — specific spell suggestions, which PC should target which stat block, where the Xenomancer's *forcecage* is most likely to land.

The app works for any chase scenario. Swap the node labels, rewrite the encounter narratives, adjust the loot tables.

---

*Built in R. Run at the table. The Manticore must fly.*
