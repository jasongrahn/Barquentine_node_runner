# =============================================================================
# app.R
#
# BARQUENTINE JAILBREAK — Main Shiny Application
#
# This is the entry point for the app. Run it with:
#   shiny::runApp("path/to/barquentine/")
# or by clicking "Run App" in RStudio with this file open.
#
# ARCHITECTURE OVERVIEW:
#   app.R          ← YOU ARE HERE: UI layout + server logic
#   barquentine_data.R  ← All static data (nodes, edges, encounters, loot)
#   barquentine_map.R   ← Map rendering and click resolution
#
# For learning readers:
#   A Shiny app has two halves:
#     ui     = what the user SEES (HTML layout, inputs, output placeholders)
#     server = what the app DOES (reactive logic, data processing, rendering)
#
#   They communicate through INPUT objects (things the user changed)
#   and OUTPUT objects (things the server rendered for display).
#   reactiveValues() is the app's "memory" — it holds all session state
#   and automatically triggers re-renders when any value changes.
# =============================================================================

library(shiny)
library(dplyr)
library(tibble)
library(jsonlite)
library(plotly)
library(ggplot2)

# Load our custom modules — order matters: data must load before map
source("barquentine_data.R")
source("barquentine_map.R")


# =============================================================================
# SECTION 1: CSS STYLING
#
# Inline CSS that gives the app its dark, tense aesthetic.
# We inject this via tags$style() inside the UI.
# For learning readers: this is standard CSS — nothing Shiny-specific here.
# =============================================================================

APP_CSS <- "

  /* ── Base colours ─────────────────────────────────────────────────────── */
  body, .container-fluid {
    background-color: #0d0d1a;
    color: #e8e8f0;
    font-family: 'Georgia', serif;
  }

  /* ── Panel cards ──────────────────────────────────────────────────────── */
  .panel-card {
    background-color: #14142b;
    border: 1px solid #2a2a4a;
    border-radius: 6px;
    padding: 14px 16px;
    margin-bottom: 14px;
  }

  /* ── Section headers inside panels ───────────────────────────────────── */
  .panel-header {
    font-size: 11px;
    font-weight: bold;
    letter-spacing: 2px;
    text-transform: uppercase;
    color: #6666aa;
    border-bottom: 1px solid #2a2a4a;
    padding-bottom: 6px;
    margin-bottom: 10px;
  }

  /* ── Counter displays ─────────────────────────────────────────────────── */
  .counter-block {
    text-align: center;
    padding: 10px 6px;
  }
  .counter-label {
    font-size: 10px;
    letter-spacing: 1.5px;
    text-transform: uppercase;
    color: #888899;
    margin-bottom: 4px;
  }
  .counter-value {
    font-size: 32px;
    font-weight: bold;
    line-height: 1;
  }
  .counter-max {
    font-size: 13px;
    color: #888899;
  }
  .counter-failed  { color: #cc4444; }
  .counter-steps   { color: #c8a227; }
  .counter-warning { color: #ff6633; animation: pulse 1s infinite; }

  @keyframes pulse {
    0%   { opacity: 1.0; }
    50%  { opacity: 0.5; }
    100% { opacity: 1.0; }
  }

  /* ── Encounter result card ────────────────────────────────────────────── */
  .encounter-card {
    background-color: #0d0d1a;
    border-left: 4px solid #4a6fa5;
    padding: 12px 14px;
    border-radius: 0 4px 4px 0;
    margin-bottom: 10px;
  }
  .encounter-card.tier-jackpot     { border-left-color: #ffd700; }
  .encounter-card.tier-windfall    { border-left-color: #c8a227; }
  .encounter-card.tier-fortunate   { border-left-color: #4a8f5a; }
  .encounter-card.tier-neutral     { border-left-color: #4a6fa5; }
  .encounter-card.tier-dangerous   { border-left-color: #c87428; }
  .encounter-card.tier-dire        { border-left-color: #aa2222; }
  .encounter-card.tier-overwhelming{ border-left-color: #880088; }
  .encounter-card.tier-flare       { border-left-color: #ff2222;
                                     animation: pulse 0.8s infinite; }
  .encounter-card.tier-sacrifice   { border-left-color: #660000;
                                     background-color: #1a0000;
                                     animation: pulse 1.2s infinite; }

  .encounter-tier-label {
    font-size: 11px;
    font-weight: bold;
    letter-spacing: 2px;
    text-transform: uppercase;
    margin-bottom: 4px;
  }
  .encounter-title {
    font-size: 18px;
    font-weight: bold;
    color: #e8e8f0;
    margin-bottom: 8px;
  }
  .encounter-narrative {
    font-style: italic;
    color: #c8c8d8;
    line-height: 1.6;
    margin-bottom: 10px;
  }
  .encounter-mechanical {
    font-size: 12px;
    color: #888899;
    background-color: #14142b;
    padding: 8px 10px;
    border-radius: 4px;
    font-family: 'Courier New', monospace;
    line-height: 1.5;
  }

  /* ── Loot log items ───────────────────────────────────────────────────── */
  .loot-item {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 5px 0;
    border-bottom: 1px solid #1e1e3a;
    font-size: 13px;
  }
  .loot-item:last-child { border-bottom: none; }
  .loot-name { flex: 1; }
  .loot-rarity {
    font-size: 10px;
    letter-spacing: 1px;
    text-transform: uppercase;
    padding: 2px 6px;
    border-radius: 3px;
    margin-left: 8px;
  }
  .rarity-consumable { background: #1a3a1a; color: #66aa66; }
  .rarity-uncommon   { background: #1a2a3a; color: #6699cc; }
  .rarity-rare       { background: #1a1a3a; color: #9966cc; }
  .rarity-very-rare  { background: #2a1a3a; color: #cc66cc; }
  .rarity-legendary  { background: #3a2a00; color: #ffaa00; }
  .rarity-artifact   { background: #3a0000; color: #ff6666; }

  /* ── Mission log feed ─────────────────────────────────────────────────── */
  .log-entry {
    font-size: 12px;
    padding: 4px 0;
    border-bottom: 1px solid #1e1e3a;
    color: #aaaacc;
    line-height: 1.4;
  }
  .log-entry:last-child { border-bottom: none; }
  .log-entry .log-node  { color: #c8a227; font-weight: bold; }
  .log-entry .log-tier  { font-weight: bold; }

  /* ── Buttons ──────────────────────────────────────────────────────────── */
  .btn-gm {
    background-color: #1e1e3a;
    color: #e8e8f0;
    border: 1px solid #3a3a6a;
    border-radius: 4px;
    width: 100%;
    margin-bottom: 6px;
    font-size: 13px;
  }
  .btn-gm:hover { background-color: #2a2a4a; color: #ffffff; }

  .btn-confirm {
    background-color: #2a4a2a;
    color: #88cc88;
    border: 1px solid #4a7a4a;
    border-radius: 4px;
    width: 100%;
    font-size: 14px;
    font-weight: bold;
    margin-top: 4px;
  }
  .btn-confirm:hover { background-color: #3a6a3a; }

  .btn-jettison {
    background-color: #3a1a00;
    color: #cc6622;
    border: 1px solid #6a3a00;
    font-size: 11px;
    padding: 2px 8px;
    border-radius: 3px;
  }

  .btn-undo {
    background-color: #1a1a2a;
    color: #888899;
    border: 1px solid #2a2a3a;
    width: 100%;
    font-size: 12px;
    margin-top: 6px;
  }
  .btn-undo:disabled { opacity: 0.3; cursor: not-allowed; }

  .btn-danger {
    background-color: #3a0000;
    color: #cc4444;
    border: 1px solid #6a0000;
    width: 100%;
    font-size: 13px;
  }

  /* ── Node pending indicator ───────────────────────────────────────────── */
  #pending-node-display {
    font-size: 22px;
    font-weight: bold;
    color: #f0c040;
    text-align: center;
    padding: 8px 0;
  }

  /* ── End state overlays ───────────────────────────────────────────────── */
  .end-state-overlay {
    text-align: center;
    padding: 30px;
    border-radius: 8px;
    margin: 10px 0;
  }
  .end-escaped  { background-color: #0a2a0a; border: 2px solid #22aa44; }
  .end-captured { background-color: #2a0a0a; border: 2px solid #aa2222; }
  .end-cutoff   { background-color: #2a1a00; border: 2px solid #aa6600; }
  .end-trapped  { background-color: #1a001a; border: 2px solid #880088; }
  .end-state-title { font-size: 28px; font-weight: bold; margin-bottom: 12px; }

  /* ── Tabs ─────────────────────────────────────────────────────────────── */
  .nav-tabs > li > a {
    color: #8888aa;
    background-color: #14142b;
    border-color: #2a2a4a;
    font-size: 12px;
  }
  .nav-tabs > li.active > a {
    color: #e8e8f0;
    background-color: #0d0d1a;
    border-color: #2a2a4a #2a2a4a #0d0d1a;
  }
  .tab-content { padding-top: 10px; }

  /* ── Number input ─────────────────────────────────────────────────────── */
  .form-control {
    background-color: #1e1e3a;
    color: #e8e8f0;
    border: 1px solid #3a3a6a;
    font-size: 20px;
    text-align: center;
  }
  label { color: #8888aa; font-size: 12px; letter-spacing: 1px; }

  /* ── Config panel ─────────────────────────────────────────────────────── */
  #config-panel {
    background-color: #14142b;
    border: 1px solid #4a4a6a;
    border-radius: 6px;
    padding: 16px;
    margin-bottom: 14px;
  }

  /* ── Scrollable log ───────────────────────────────────────────────────── */
  .log-scroll {
    max-height: 280px;
    overflow-y: auto;
    scrollbar-width: thin;
    scrollbar-color: #3a3a6a #14142b;
  }
"


# =============================================================================
# SECTION 2: UI DEFINITION
#
# Three-column layout:
#   Left  (col-3): GM controls only — roll input, node selection, config
#   Centre(col-6): The map — dominates the shared screen
#   Right (col-3): Encounter display, counters, loot log, mission log
#
# For learning readers:
#   fluidRow() + column() is Bootstrap's grid system. 12 columns total.
#   col-3 + col-6 + col-3 = 12. Each column() call takes a width argument.
# =============================================================================

ui <- fluidPage(
    
    # Inject our CSS and set the page title
    tags$head(
        tags$style(HTML(APP_CSS)),
        tags$title("Barquentine Jailbreak")
    ),
    
    # ── PAGE TITLE BAR ─────────────────────────────────────────────────────────
    fluidRow(
        column(12,
               div(style = "text-align:center; padding: 10px 0 6px 0;",
                   tags$h2("BARQUENTINE JAILBREAK",
                           style = "color:#c8a227; letter-spacing:4px; font-size:22px; margin:0;"),
                   tags$p("THE MANTICORE MUST FLY",
                          style = "color:#555577; letter-spacing:3px; font-size:11px; margin:2px 0 0 0;")
               )
        )
    ),
    
    # ── AUTO-START ─────────────────────────────────────────────────────────────
    # Config values are locked to SESSION_CONFIG_DEFAULTS in barquentine_data.R.
    # The chase begins automatically — no config screen needed.
    # Hidden button triggered by JavaScript on page load.
    tags$div(style = "display:none;",
             actionButton("btn_begin", "begin")
    ),
    
    # ── MAIN THREE-COLUMN LAYOUT ───────────────────────────────────────────────
    fluidRow(
        
        # ════════════════════════════════════════════════════════════════════════
        # LEFT PANEL — GM Controls
        # Only you interact with this. Players don't need to see it clearly.
        # ════════════════════════════════════════════════════════════════════════
        column(3,
               
               # --- Selected Node Display ---
               # Shows which node is "pending" — clicked on map but not yet rolled for.
               conditionalPanel(
                   condition = "output.session_active == true",
                   div(class = "panel-card",
                       div(class = "panel-header", "SELECTED DESTINATION"),
                       div(id = "pending-node-display",
                           uiOutput("pending_node_label")
                       ),
                       tags$p(style = "font-size:11px; color:#555577; text-align:center; margin:0;",
                              "Click a node on the map to select it")
                   )
               ),
               
               # --- Roll Input ---
               conditionalPanel(
                   condition = "output.pending_node_id > 0",
                   div(class = "panel-card",
                       div(class = "panel-header", "D100 ROLL"),
                       numericInput("roll_input", label = NULL,
                                    value = NA, min = 1, max = 100, step = 1),
                       actionButton("btn_confirm_roll", "CONFIRM ROLL",
                                    class = "btn btn-confirm")
                   )
               ),
               
               # --- Counter Controls ---
               # Manual override buttons in case something needs correcting
               conditionalPanel(
                   condition = "output.session_active == true",
                   div(class = "panel-card",
                       div(class = "panel-header", "MANUAL COUNTER OVERRIDES"),
                       fluidRow(
                           column(6,
                                  actionButton("btn_inc_failed",  "+ FAILED",  class = "btn btn-gm btn-danger"),
                                  actionButton("btn_dec_failed",  "– FAILED",  class = "btn btn-gm")
                           ),
                           column(6,
                                  actionButton("btn_inc_steps",   "+ STEP",    class = "btn btn-gm"),
                                  actionButton("btn_dec_steps",   "– STEP",    class = "btn btn-gm")
                           )
                       )
                   )
               ),
               
               # --- Gangway Break Control ---
               # Appears only when the current encounter is a gangway break
               conditionalPanel(
                   condition = "output.show_gangway_break == true",
                   div(class = "panel-card",
                       div(class = "panel-header", style = "color:#cc4444;", "⚠ GANGWAY BREAK"),
                       tags$p(style = "font-size:12px; color:#cc8888;",
                              "Select the edge to collapse:"),
                       uiOutput("gangway_edge_selector"),
                       actionButton("btn_break_edge", "COLLAPSE THIS GANGWAY",
                                    class = "btn btn-danger")
                   )
               ),
               
               # --- Jettison Control ---
               conditionalPanel(
                   condition = "output.jettison_available == true",
                   div(class = "panel-card",
                       div(class = "panel-header", style = "color:#cc6622;", "⚡ JETTISON OPTION"),
                       tags$p(style = "font-size:12px; color:#cc8888;",
                              "Throw half the haul overboard to absorb this failure."
                       ),
                       uiOutput("jettison_preview"),
                       actionButton("btn_jettison", "JETTISON THE LOOT",
                                    class = "btn btn-danger",
                                    style = "background-color:#3a1a00; border-color:#aa4400;")
                   )
               ),
               
               # --- Neutral Success De-increment Button ---
               # Only visible when: neutral roll + failed counter > 0 + once-per-session not used
               conditionalPanel(
                   condition = "output.show_neutral_recovery == true",
                   div(class = "panel-card",
                       div(class = "panel-header", style = "color:#4a8f5a;", "✓ NEUTRAL SUCCESS"),
                       tags$p(style = "font-size:12px; color:#88bb88;",
                              "The party succeeded the challenge. Recover one failed encounter?"
                       ),
                       actionButton("btn_neutral_recovery", "RECOVER ONE FAILURE",
                                    class = "btn btn-confirm",
                                    style = "background-color:#1a3a1a; border-color:#4a7a4a;")
                   )
               ),
               
               # --- Undo Button ---
               conditionalPanel(
                   condition = "output.session_active == true",
                   div(class = "panel-card",
                       div(class = "panel-header", "SAFETY NET"),
                       actionButton("btn_undo", "↩ UNDO LAST ACTION",
                                    class = "btn btn-undo"),
                       tags$p(id = "undo-status", style = "font-size:11px; color:#555577; text-align:center; margin:4px 0 0 0;",
                              "One step back. Disabled after Flare.")
                   )
               ),
               
               # --- Save / Load State ---
               conditionalPanel(
                   condition = "output.session_active == true",
                   div(class = "panel-card",
                       div(class = "panel-header", "SESSION BREAK"),
                       downloadButton("btn_save_state", "SAVE STATE",
                                      class = "btn btn-gm",
                                      style = "width:100%; margin-bottom:6px;"),
                       fileInput("btn_load_state", label = NULL,
                                 buttonLabel = "LOAD STATE",
                                 placeholder = "No file selected",
                                 accept = ".json")
                   )
               )
        ), # end left column
        
        # ════════════════════════════════════════════════════════════════════════
        # CENTRE PANEL — The Map
        # This is what players watch. Takes up half the screen.
        # ════════════════════════════════════════════════════════════════════════
        column(6,
               
               # The map plot output. height is set in renderPlotly.
               plotlyOutput("chase_map", height = "520px"),
               
               # End-state overlay — replaces the map when the chase ends
               uiOutput("end_state_display")
               
        ), # end centre column
        
        # ════════════════════════════════════════════════════════════════════════
        # RIGHT PANEL — Encounter + Loot + Log
        # Also player-visible, but GM controls are on the left.
        # ════════════════════════════════════════════════════════════════════════
        column(3,
               
               # --- Counter display (redundant with map overlay; larger and clearer) ---
               conditionalPanel(
                   condition = "output.session_active == true",
                   div(class = "panel-card",
                       fluidRow(
                           column(4,
                                  div(class = "counter-block",
                                      div(class = "counter-label", "Failed Encounters"),
                                      uiOutput("counter_failed_display")
                                  )
                           ),
                           column(4,
                                  div(class = "counter-block",
                                      div(class = "counter-label", "Total Steps"),
                                      uiOutput("counter_steps_display")
                                  )
                           ),
                           column(4,
                                  div(class = "counter-block",
                                      div(class = "counter-label", "Parents Safe"),
                                      uiOutput("counter_parents_display")
                                  )
                           )
                       )
                   )
               ),
               
               # --- Encounter Result (tabbed: Mission Log for players, GM Notes for you) ---
               conditionalPanel(
                   condition = "output.session_active == true",
                   div(class = "panel-card",
                       tabsetPanel(id = "right_tabs",
                                   
                                   # MISSION LOG tab — running narrative feed, player-visible
                                   tabPanel("MISSION LOG",
                                            div(class = "log-scroll",
                                                uiOutput("mission_log_display")
                                            )
                                   ),
                                   
                                   # ENCOUNTER tab — current encounter card after each roll
                                   tabPanel("ENCOUNTER",
                                            uiOutput("encounter_display")
                                   )
                       )
                   )
               ),
               
               # --- Loot Log ---
               conditionalPanel(
                   condition = "output.session_active == true",
                   div(class = "panel-card",
                       div(class = "panel-header", "LOOT LOG"),
                       uiOutput("loot_log_display")
                   )
               )
        ) # end right column
    ) # end main fluidRow
) # end fluidPage


# =============================================================================
# SECTION 3: SERVER LOGIC
#
# The server function runs once per user session. Everything inside it is
# reactive — it automatically re-runs when inputs or reactive values change.
#
# For learning readers:
#   - reactiveValues()  = a mutable list that triggers re-renders on change
#   - observeEvent()    = "when this input fires, do this"
#   - reactive()        = a cached computed value that updates automatically
#   - render*()         = produces output for the UI
# =============================================================================

server <- function(input, output, session) {
    
    # ==========================================================================
    # STATE INITIALISATION
    #
    # rv holds the entire session state. Everything the app "remembers"
    # lives here. When any rv value changes, any output that depends on it
    # automatically re-renders.
    # ==========================================================================
    
    rv <- reactiveValues(
        
        # Session lifecycle — starts TRUE immediately; no config screen
        session_active      = TRUE,
        session_ended       = FALSE,
        end_reason          = NULL,
        
        # Configuration locked to SESSION_CONFIG_DEFAULTS in barquentine_data.R
        max_failed          = SESSION_CONFIG_DEFAULTS$max_failed_encounters,
        max_steps           = SESSION_CONFIG_DEFAULTS$max_total_steps,
        
        # Navigation state
        current_node        = SESSION_CONFIG_DEFAULTS$starting_node,
        visited_nodes       = integer(0),   # ids of nodes already traversed
        pending_node        = NULL,         # node clicked but not yet rolled for
        live_edges          = edges,        # the edges tibble; statuses may change
        
        # Counters
        failed_count        = 0,
        step_count          = 0,
        
        # Encounter state
        current_encounter   = NULL,    # the row from encounter_entries for current roll
        current_bracket     = NULL,    # the row from encounter_brackets for current roll
        current_roll        = NULL,    # the raw d100 value
        current_roll_modified = NULL,  # after node modifier applied (shown in encounter card)
        current_loot        = NULL,    # loot item drawn this encounter, if any
        jettison_available  = FALSE,   # TRUE when jettison is a legal option
        gangway_break_mode  = FALSE,   # TRUE when encounter requires edge collapse
        neutral_recovery_available = FALSE,  # TRUE when neutral success can de-increment
        recovery_used       = FALSE,   # once-per-session neutral recovery flag
        undo_locked         = FALSE,   # TRUE after a Flare (95-99) or Sacrifice (100)
        
        # Parents tracker — starts at 2 (Alistair + Victoria).
        # A roll of exactly 100 decrements this. Reaching 0 means the rescue
        # fails even if the party reaches the Manticore.
        parents_remaining   = 2L,
        
        # Loot log — grows as items are found.
        # IMPORTANT: must include jettison_priority so resolve_jettison() can sort
        # consumables before magic items. Omitting this column caused the crash.
        loot_log            = tibble(
            item_id           = character(0),
            name              = character(0),
            tier              = character(0),
            rarity            = character(0),
            jettison_priority = numeric(0),
            display_desc      = character(0)
        ),
        
        # Session log — narrative feed; grows each encounter
        # Each entry: node_label, roll, tier_label, title, narrative_summary, action
        session_log         = tibble(
            step        = integer(0),
            node_label  = character(0),
            roll        = integer(0),
            tier_label  = character(0),
            title       = character(0),
            summary     = character(0)
        ),
        
        # Undo snapshot — holds a complete copy of rv state before last action
        # Restoring this snapshot is the one-step undo mechanism.
        undo_snapshot       = NULL
    )
    
    
    # ==========================================================================
    # HELPER: SAVE UNDO SNAPSHOT
    #
    # Call this BEFORE any state-changing action to capture the pre-action state.
    # We snapshot only the values that matter for undo — not the snapshot itself
    # (that would be circular) and not config values (those don't change in-session).
    # ==========================================================================
    
    save_undo_snapshot <- function() {
        rv$undo_snapshot <- list(
            current_node       = rv$current_node,
            visited_nodes      = rv$visited_nodes,
            pending_node       = rv$pending_node,
            live_edges         = rv$live_edges,
            failed_count       = rv$failed_count,
            step_count         = rv$step_count,
            current_encounter  = rv$current_encounter,
            current_bracket    = rv$current_bracket,
            current_roll       = rv$current_roll,
            current_roll_modified = rv$current_roll_modified,
            current_loot       = rv$current_loot,
            jettison_available = rv$jettison_available,
            gangway_break_mode = rv$gangway_break_mode,
            neutral_recovery_available = rv$neutral_recovery_available,
            recovery_used      = rv$recovery_used,
            undo_locked        = rv$undo_locked,
            parents_remaining  = rv$parents_remaining,
            loot_log           = rv$loot_log,
            session_log        = rv$session_log
        )
    }
    
    
    # ==========================================================================
    # HELPER: CHECK END CONDITIONS
    #
    # Called after every state change that could trigger a game-over.
    # Returns the end reason string if the game is over, NULL otherwise.
    # ==========================================================================
    
    check_end_conditions <- function() {
        
        # Win condition: party reached the Manticore with at least one parent
        if (rv$current_node == SESSION_CONFIG_DEFAULTS$ending_node &&
            rv$parents_remaining > 0) {
            return("escaped")
        }
        
        # Bittersweet: reached the Manticore but both parents were lost
        if (rv$current_node == SESSION_CONFIG_DEFAULTS$ending_node &&
            rv$parents_remaining == 0) {
            return("escaped_alone")
        }
        
        # Failure: both parents sacrificed before reaching the Manticore
        if (rv$parents_remaining == 0 &&
            rv$current_node != SESSION_CONFIG_DEFAULTS$ending_node) {
            return("parents_lost")
        }
        
        # Failure: too many failed encounters
        if (rv$failed_count >= rv$max_failed) {
            return("captured")
        }
        
        # Failure: too many steps
        if (rv$step_count >= rv$max_steps) {
            return("cutoff")
        }
        
        # Failure: all forward paths broken
        forward_edges <- rv$live_edges |>
            filter(from == rv$current_node, status == "open")
        if (nrow(forward_edges) == 0 &&
            rv$current_node != SESSION_CONFIG_DEFAULTS$ending_node) {
            return("trapped")
        }
        
        return(NULL)
    }
    
    
    # ==========================================================================
    # HELPER: APPEND TO SESSION LOG
    # ==========================================================================
    
    log_entry <- function(node_label, roll, tier_label, title, summary) {
        new_row <- tibble(
            step       = rv$step_count,
            node_label = node_label,
            roll       = as.integer(roll),
            tier_label = tier_label,
            title      = title,
            summary    = summary
        )
        rv$session_log <- bind_rows(rv$session_log, new_row)
    }
    
    
    # ==========================================================================
    # BEGIN CHASE — session starts immediately on app load.
    # Config values are taken directly from SESSION_CONFIG_DEFAULTS.
    # To change thresholds edit barquentine_data.R before launching.
    # No button click needed — rv$session_active starts TRUE.
    # ==========================================================================
    
    # (No observeEvent needed — session_active is initialised TRUE in rv below)
    
    
    # ==========================================================================
    # MAP CLICK — the core interaction
    #
    # When GM clicks a node on the map, plotly fires a "plotly_click" event.
    # We read it with event_data(), resolve which node was clicked using
    # our resolve_map_click() helper, and store it as rv$pending_node.
    #
    # Nothing happens mechanically yet — the party doesn't move, no counter
    # increments. That only happens after the roll is confirmed.
    # ==========================================================================
    
    observeEvent(event_data("plotly_click", source = "chase_map"), {
        
        # Ignore clicks if session isn't active or game has ended
        if (!rv$session_active || rv$session_ended) return()
        
        click <- event_data("plotly_click", source = "chase_map")
        
        # Resolve which node was clicked — forward/lateral moves via open edges,
        # OR backward moves onto previously visited nodes (press-your-luck design).
        node_id <- resolve_map_click(click, rv$live_edges, rv$current_node, rv$visited_nodes)
        
        if (!is.na(node_id)) {
            rv$pending_node <- node_id
            
            # Reset the roll input field to blank when a new node is selected
            updateNumericInput(session, "roll_input", value = NA)
            
            # Clear previous encounter state — fresh slate for new node
            rv$current_encounter  <- NULL
            rv$current_bracket    <- NULL
            rv$jettison_available <- FALSE
            rv$gangway_break_mode <- FALSE
            rv$neutral_recovery_available <- FALSE
        }
    })
    
    
    # ==========================================================================
    # CONFIRM ROLL — the main encounter resolution
    #
    # Flow:
    #   1. Validate the roll input (1–100)
    #   2. Save undo snapshot
    #   3. Look up encounter bracket and entry
    #   4. Draw loot if applicable
    #   5. Update counters
    #   6. Move party to new node
    #   7. Log the result
    #   8. Check end conditions
    # ==========================================================================
    
    observeEvent(input$btn_confirm_roll, {
        
        # --- Validation ---
        roll <- input$roll_input
        if (is.null(roll) || is.na(roll) || roll < 1 || roll > 100) {
            showNotification("Enter a roll between 1 and 100.", type = "warning")
            return()
        }
        if (is.null(rv$pending_node)) {
            showNotification("Select a destination node on the map first.", type = "warning")
            return()
        }
        
        # --- Snapshot for undo ---
        save_undo_snapshot()
        
        # --- Apply node modifier before bracket lookup ---
        # Short-path nodes (Watch Post, Upper Gun Deck) carry a +20 modifier.
        # This represents outer-hull exposure: more guards, less cover, open sightlines.
        # The modified roll is capped at 100 and shown in the encounter card so
        # players understand why they're hitting harder brackets.
        node_modifier  <- nodes |> filter(id == rv$pending_node) |> pull(roll_modifier)
        modified_roll  <- min(100L, as.integer(roll) + node_modifier)
        
        bracket   <- get_bracket(modified_roll)
        encounter <- get_encounter(bracket$bracket_id)
        
        rv$current_roll          <- as.integer(roll)
        rv$current_roll_modified <- modified_roll
        rv$current_bracket       <- bracket
        rv$current_encounter     <- encounter
        
        # --- Loot draw ---
        # Only draw loot if this bracket/encounter produces a reward
        drawn_loot <- NULL
        if (!is.na(encounter$loot_tier)) {
            drawn_loot <- get_loot(encounter$loot_tier)
            rv$current_loot <- drawn_loot
            # Add to loot log — must include jettison_priority for resolve_jettison()
            rv$loot_log <- bind_rows(rv$loot_log,
                                     drawn_loot |> select(item_id, name, tier, rarity, jettison_priority, display_desc)
            )
        } else {
            rv$current_loot <- NULL
        }
        
        # --- Handle Flare (95–99): auto counter increment + auto gangway break ---
        if (bracket$auto_fail && bracket$tier == "flare") {
            rv$failed_count  <- rv$failed_count + 1
            rv$undo_locked   <- TRUE
            rv$jettison_available <- FALSE
            rv$neutral_recovery_available <- FALSE
            
            # Auto-break the first open forward edge from the current node.
            # Priority: non-lateral (main route) edges first, then lateral.
            # This means the most natural forward path breaks, not a side hatch.
            forward_edges <- rv$live_edges |>
                filter(from == rv$current_node, status == "open") |>
                arrange(route == "lateral")   # FALSE sorts before TRUE — main routes first
            
            if (nrow(forward_edges) > 0) {
                break_edge_id <- forward_edges$edge_id[1]
                rv$live_edges <- rv$live_edges |>
                    mutate(status = if_else(edge_id == break_edge_id, "broken", status))
                
                log_entry(
                    node_label = nodes |> filter(id == rv$current_node) |> pull(label),
                    roll       = rv$current_roll_modified,
                    tier_label = "✕ GANGWAY",
                    title      = "Flare — Gangway Lost",
                    summary    = paste("Auto-broke edge", break_edge_id, "—", forward_edges$label[1])
                )
            }
            
            # --- Handle Sacrifice (roll exactly 100) ---
        } else if (bracket$auto_fail && bracket$tier == "sacrifice") {
            rv$parents_remaining <- max(0L, rv$parents_remaining - 1L)
            rv$undo_locked       <- TRUE
            rv$jettison_available <- FALSE
            rv$neutral_recovery_available <- FALSE
            
        } else {
            # Normal (non-auto-fail) encounter — check jettison and neutral recovery
            has_loot_to_jettison <- nrow(rv$loot_log |>
                                             filter(!is.na(jettison_priority))) > 0
            rv$jettison_available <- bracket$jettison_eligible && has_loot_to_jettison
            rv$neutral_recovery_available <- (
                bracket$can_de_increment &&
                    rv$failed_count > 0 &&
                    !rv$recovery_used
            )
        }
        
        # Gangway break mode
        rv$gangway_break_mode <- encounter$gangway_break
        
        # --- Move the party ---
        # The party moves to the pending node regardless of roll outcome.
        # (Fail-forward design: they keep their progress, counter ticks separately.)
        prev_node        <- rv$current_node
        rv$visited_nodes <- c(rv$visited_nodes, rv$current_node)
        rv$current_node  <- rv$pending_node
        rv$pending_node  <- NULL
        rv$step_count    <- rv$step_count + 1
        
        # --- Log the result ---
        dest_label <- nodes |> filter(id == rv$current_node) |> pull(label)
        log_entry(
            node_label = dest_label,
            roll       = roll,
            tier_label = bracket$tier_label,
            title      = encounter$title,
            summary    = substr(encounter$narrative, 1, 80)  # truncate for log display
        )
        
        # --- Check end conditions ---
        end <- check_end_conditions()
        if (!is.null(end)) {
            rv$session_ended <- TRUE
            rv$end_reason    <- end
        }
    })
    
    
    # ==========================================================================
    # JETTISON — player elects to throw loot to absorb a failed counter
    # ==========================================================================
    
    observeEvent(input$btn_jettison, {
        save_undo_snapshot()
        
        result <- resolve_jettison(rv$loot_log)
        
        if (result$nothing_to_jettison) {
            showNotification("Nothing left to jettison.", type = "warning")
            return()
        }
        
        # Update loot log to only the kept items
        rv$loot_log <- result$kept
        
        # Log what was thrown overboard
        jettisoned_names <- paste(result$removed$name, collapse = ", ")
        log_entry(
            node_label = nodes |> filter(id == rv$current_node) |> pull(label),
            roll       = rv$current_roll %||% 0,
            tier_label = "⬇ JETTISON",
            title      = "Loot Overboard",
            summary    = paste("Jettisoned:", jettisoned_names)
        )
        
        # Jettison absorbs the counter increment — no increment fires
        rv$jettison_available <- FALSE
        rv$gangway_break_mode <- FALSE  # jettison also resolves gangway consequences
    })
    
    
    # ==========================================================================
    # NEUTRAL RECOVERY — de-increment failed counter on Neutral success
    # ==========================================================================
    
    observeEvent(input$btn_neutral_recovery, {
        save_undo_snapshot()
        rv$failed_count <- max(0, rv$failed_count - 1)
        rv$recovery_used <- TRUE
        rv$neutral_recovery_available <- FALSE
        
        log_entry(
            node_label = nodes |> filter(id == rv$current_node) |> pull(label),
            roll       = rv$current_roll %||% 0,
            tier_label = "✓ RECOVERY",
            title      = "Challenge Succeeded",
            summary    = "Party's success reduced the heat by one."
        )
    })
    
    
    # ==========================================================================
    # GANGWAY BREAK — GM selects which edge to collapse
    # ==========================================================================
    
    observeEvent(input$btn_break_edge, {
        req(input$gangway_edge_select)
        save_undo_snapshot()
        
        selected_edge_id <- input$gangway_edge_select
        
        rv$live_edges <- rv$live_edges |>
            mutate(status = if_else(edge_id == selected_edge_id, "broken", status))
        
        rv$gangway_break_mode <- FALSE
        
        log_entry(
            node_label = nodes |> filter(id == rv$current_node) |> pull(label),
            roll       = rv$current_roll %||% 0,
            tier_label = "✕ GANGWAY",
            title      = "Gangway Collapsed",
            summary    = paste("Edge", selected_edge_id, "is now impassable.")
        )
        
        # After breaking an edge, re-check if party is now trapped
        end <- check_end_conditions()
        if (!is.null(end)) {
            rv$session_ended <- TRUE
            rv$end_reason    <- end
        }
    })
    
    
    # ==========================================================================
    # MANUAL COUNTER OVERRIDES
    # ==========================================================================
    
    observeEvent(input$btn_inc_failed, {
        save_undo_snapshot()
        rv$failed_count <- rv$failed_count + 1
        end <- check_end_conditions()
        if (!is.null(end)) { rv$session_ended <- TRUE; rv$end_reason <- end }
    })
    
    observeEvent(input$btn_dec_failed, {
        save_undo_snapshot()
        rv$failed_count <- max(0, rv$failed_count - 1)
    })
    
    observeEvent(input$btn_inc_steps, {
        save_undo_snapshot()
        rv$step_count <- rv$step_count + 1
        end <- check_end_conditions()
        if (!is.null(end)) { rv$session_ended <- TRUE; rv$end_reason <- end }
    })
    
    observeEvent(input$btn_dec_steps, {
        save_undo_snapshot()
        rv$step_count <- max(0, rv$step_count - 1)
    })
    
    
    # ==========================================================================
    # UNDO — restore the pre-action snapshot
    # ==========================================================================
    
    observeEvent(input$btn_undo, {
        if (rv$undo_locked) {
            showNotification("Undo is disabled after a Flare result.", type = "error")
            return()
        }
        if (is.null(rv$undo_snapshot)) {
            showNotification("Nothing to undo.", type = "warning")
            return()
        }
        
        snap <- rv$undo_snapshot
        
        # Restore all snapshotted values
        rv$current_node       <- snap$current_node
        rv$visited_nodes      <- snap$visited_nodes
        rv$pending_node       <- snap$pending_node
        rv$live_edges         <- snap$live_edges
        rv$failed_count       <- snap$failed_count
        rv$step_count         <- snap$step_count
        rv$current_encounter  <- snap$current_encounter
        rv$current_bracket    <- snap$current_bracket
        rv$current_roll       <- snap$current_roll
        rv$current_roll_modified <- snap$current_roll_modified
        rv$current_loot       <- snap$current_loot
        rv$jettison_available <- snap$jettison_available
        rv$gangway_break_mode <- snap$gangway_break_mode
        rv$neutral_recovery_available <- snap$neutral_recovery_available
        rv$recovery_used      <- snap$recovery_used
        rv$undo_locked        <- snap$undo_locked
        rv$parents_remaining  <- snap$parents_remaining
        rv$loot_log           <- snap$loot_log
        rv$session_log        <- snap$session_log
        
        # Clear the snapshot — can't undo an undo
        rv$undo_snapshot <- NULL
        rv$session_ended <- FALSE
        rv$end_reason    <- NULL
        
        showNotification("Last action undone.", type = "message")
    })
    
    
    # ==========================================================================
    # SAVE STATE — export full session state as JSON
    # ==========================================================================
    
    output$btn_save_state <- downloadHandler(
        filename = function() {
            paste0("barquentine_session_", format(Sys.time(), "%Y%m%d_%H%M"), ".json")
        },
        content = function(file) {
            state <- list(
                saved_at          = as.character(Sys.time()),
                max_failed        = rv$max_failed,
                max_steps         = rv$max_steps,
                current_node      = rv$current_node,
                visited_nodes     = rv$visited_nodes,
                failed_count      = rv$failed_count,
                step_count        = rv$step_count,
                recovery_used     = rv$recovery_used,
                undo_locked       = rv$undo_locked,
                parents_remaining = rv$parents_remaining,
                live_edges        = rv$live_edges,
                loot_log          = rv$loot_log,
                session_log       = rv$session_log
            )
            write_json(state, file, pretty = TRUE, auto_unbox = TRUE)
        }
    )
    
    
    # ==========================================================================
    # LOAD STATE — import a previously saved JSON
    # ==========================================================================
    
    observeEvent(input$btn_load_state, {
        req(input$btn_load_state)
        tryCatch({
            state <- read_json(input$btn_load_state$datapath, simplifyVector = TRUE)
            
            rv$max_failed         <- state$max_failed
            rv$max_steps          <- state$max_steps
            rv$current_node       <- state$current_node
            rv$visited_nodes      <- state$visited_nodes
            rv$failed_count       <- state$failed_count
            rv$step_count         <- state$step_count
            rv$recovery_used      <- state$recovery_used
            rv$undo_locked        <- state$undo_locked
            rv$parents_remaining  <- state$parents_remaining %||% 2L
            rv$live_edges         <- as_tibble(state$live_edges)
            rv$loot_log           <- as_tibble(state$loot_log)
            rv$session_log        <- as_tibble(state$session_log)
            rv$session_active <- TRUE
            rv$session_ended  <- FALSE
            rv$end_reason     <- NULL
            rv$undo_snapshot  <- NULL
            
            showNotification("Session state loaded successfully.", type = "message")
        }, error = function(e) {
            showNotification(paste("Load failed:", e$message), type = "error")
        })
    })
    
    
    # ==========================================================================
    # OUTPUTS — everything the UI renders
    # ==========================================================================
    
    # --- session_active: used by conditionalPanel conditions ---
    # Note: outputOptions with suspendWhenHidden = FALSE is required for
    # conditionalPanel to work correctly with logical outputs.
    output$session_active <- reactive({ rv$session_active })
    outputOptions(output, "session_active", suspendWhenHidden = FALSE)
    
    output$pending_node_id <- reactive({ if (!is.null(rv$pending_node)) rv$pending_node else 0 })
    outputOptions(output, "pending_node_id", suspendWhenHidden = FALSE)
    
    output$show_gangway_break <- reactive({ rv$gangway_break_mode })
    outputOptions(output, "show_gangway_break", suspendWhenHidden = FALSE)
    
    output$jettison_available <- reactive({ rv$jettison_available })
    outputOptions(output, "jettison_available", suspendWhenHidden = FALSE)
    
    output$show_neutral_recovery <- reactive({ rv$neutral_recovery_available })
    outputOptions(output, "show_neutral_recovery", suspendWhenHidden = FALSE)
    
    
    # --- THE MAP ---
    output$chase_map <- renderPlotly({
        req(rv$session_active)
        
        # suppressWarnings() hides the expected "Ignoring unknown aesthetics: text"
        # warning from ggplotly() — we confirmed this is benign.
        suppressWarnings(
            build_chase_map(
                current_node  = rv$current_node,
                visited_nodes = rv$visited_nodes,
                current_edges = rv$live_edges
            )
        )
    })
    
    
    # --- PENDING NODE LABEL ---
    output$pending_node_label <- renderUI({
        if (is.null(rv$pending_node)) {
            tags$span(style = "color:#555577; font-size:14px;", "— none selected —")
        } else {
            node_name <- nodes |> filter(id == rv$pending_node) |> pull(label)
            tags$span(node_name)
        }
    })
    
    
    # --- COUNTER DISPLAYS ---
    output$counter_failed_display <- renderUI({
        val  <- rv$failed_count
        max_ <- rv$max_failed
        cls  <- if (val >= max_ - 1) "counter-value counter-warning" else "counter-value counter-failed"
        div(
            div(class = cls, val),
            div(class = "counter-max", paste("of", max_))
        )
    })
    
    output$counter_steps_display <- renderUI({
        val  <- rv$step_count
        max_ <- rv$max_steps
        cls  <- if (val >= max_ - 2) "counter-value counter-warning" else "counter-value counter-steps"
        div(
            div(class = cls, val),
            div(class = "counter-max", paste("of", max_))
        )
    })
    
    output$counter_parents_display <- renderUI({
        val <- rv$parents_remaining
        cls <- dplyr::case_when(
            val == 2 ~ "counter-value counter-steps",
            val == 1 ~ "counter-value counter-warning",
            TRUE     ~ "counter-value counter-failed"
        )
        div(
            div(class = cls, val),
            div(class = "counter-max", "of 2")
        )
    })
    
    
    output$encounter_display <- renderUI({
        if (is.null(rv$current_encounter)) {
            return(tags$p(style = "color:#555577; font-size:13px; font-style:italic;",
                          "Roll result will appear here."))
        }
        
        enc     <- rv$current_encounter
        bracket <- rv$current_bracket
        tier    <- bracket$tier
        
        div(
            class = paste("encounter-card", paste0("tier-", tier)),
            
            # Tier label + roll display
            div(class = "encounter-tier-label",
                style = "display:flex; justify-content:space-between;",
                span(bracket$tier_label),
                span(style = "color:#888899;",
                     if (!is.null(rv$current_roll_modified) &&
                         rv$current_roll_modified != rv$current_roll) {
                         # Exposed node: show raw roll + modifier + result
                         paste0("Roll: ", rv$current_roll,
                                " + ", rv$current_roll_modified - rv$current_roll,
                                " = ", rv$current_roll_modified)
                     } else {
                         paste("Roll:", rv$current_roll)
                     }
                )
            ),
            
            # Encounter title — the only thing the players need to read
            div(class = "encounter-title", enc$title),
            
            # Narrative — read-aloud flavour text only.
            # Mechanical details (stat blocks, DCs, tactics) are intentionally
            # omitted here. You have those in D&D Beyond. Players should not
            # see combat tactics spelled out on screen.
            div(class = "encounter-narrative",
                paste0('"', enc$narrative, '"')),
            
            # Loot found — shown when a lucky roll awards an item
            if (!is.null(rv$current_loot)) {
                div(style = "margin-top:10px; padding:8px; background:#1a2a1a; border-radius:4px;",
                    tags$span(style = "font-size:11px; color:#66aa66; text-transform:uppercase; letter-spacing:1px;",
                              "ITEM FOUND: "),
                    tags$span(style = "color:#88cc88; font-weight:bold;", rv$current_loot$name),
                    tags$br(),
                    tags$span(style = "font-size:11px; color:#888899;", rv$current_loot$display_desc)
                )
            }
        )
    })
    
    
    # --- MISSION LOG (player-facing) ---
    output$mission_log_display <- renderUI({
        log <- rv$session_log
        if (nrow(log) == 0) {
            return(tags$p(style = "color:#555577; font-size:12px; font-style:italic;",
                          "The chase has not yet begun..."))
        }
        
        # Show most recent entries first
        log_rev <- log |> arrange(desc(step))
        
        entries <- lapply(seq_len(nrow(log_rev)), function(i) {
            row <- log_rev[i, ]
            div(class = "log-entry",
                tags$span(class = "log-node", row$node_label), " — ",
                tags$span(class = "log-tier", row$tier_label), ": ",
                tags$span(row$title), ". ",
                tags$span(style = "color:#777788;", row$summary)
            )
        })
        
        do.call(tagList, entries)
    })
    
    
    # --- GM NOTES (full mechanical log) ---
    output$gm_notes_display <- renderUI({
        log <- rv$session_log
        if (nrow(log) == 0) {
            return(tags$p(style = "color:#555577; font-size:12px;", "No entries yet."))
        }
        
        log_rev <- log |> arrange(desc(step))
        
        rows <- lapply(seq_len(nrow(log_rev)), function(i) {
            row <- log_rev[i, ]
            div(class = "log-entry",
                tags$span(style = "color:#c8a227;", paste0("Step ", row$step, ":")), " ",
                tags$b(row$node_label), " | Roll: ",
                tags$b(row$roll), " | ",
                tags$span(row$tier_label), " — ",
                tags$b(row$title), tags$br(),
                tags$span(style = "color:#666677;", row$summary)
            )
        })
        
        div(
            div(style = "font-size:11px; color:#888899; margin-bottom:8px;",
                paste("Failed:", rv$failed_count, "/", rv$max_failed,
                      " | Steps:", rv$step_count, "/", rv$max_steps,
                      " | Recovery used:", rv$recovery_used)
            ),
            do.call(tagList, rows)
        )
    })
    
    
    # --- LOOT LOG ---
    output$loot_log_display <- renderUI({
        log <- rv$loot_log
        if (nrow(log) == 0) {
            return(tags$p(style = "color:#555577; font-size:12px; font-style:italic;",
                          "Nothing found yet."))
        }
        
        items <- lapply(seq_len(nrow(log)), function(i) {
            item <- log[i, ]
            rarity_class <- paste0("loot-rarity rarity-",
                                   gsub(" ", "-", tolower(item$rarity)))
            div(class = "loot-item",
                div(class = "loot-name", item$name),
                div(class = rarity_class, toupper(item$rarity))
            )
        })
        
        div(
            do.call(tagList, items),
            if (nrow(log) > 0) {
                tags$p(style = "font-size:10px; color:#555577; margin-top:8px;",
                       paste(nrow(log), "item(s) — jettison removes half (consumables first)"))
            }
        )
    })
    
    
    # --- JETTISON PREVIEW ---
    output$jettison_preview <- renderUI({
        if (!rv$jettison_available) return(NULL)
        
        result <- resolve_jettison(rv$loot_log)
        if (result$nothing_to_jettison) return(tags$p("Nothing to jettison."))
        
        removed_names <- paste(result$removed$name, collapse = ", ")
        tags$p(style = "font-size:11px; color:#cc8855;",
               paste0("Will lose: ", removed_names))
    })
    
    
    # --- GANGWAY EDGE SELECTOR ---
    output$gangway_edge_selector <- renderUI({
        # Show only forward open edges from the current node
        fwd <- rv$live_edges |>
            filter(from == rv$current_node, status == "open") |>
            mutate(display = paste0(edge_id, ": ", label,
                                    " (→ Node ", to, ")"))
        
        choices <- setNames(fwd$edge_id, fwd$display)
        selectInput("gangway_edge_select", label = NULL, choices = choices)
    })
    
    
    # --- END STATE DISPLAY ---
    output$end_state_display <- renderUI({
        if (!rv$session_ended) return(NULL)
        
        reason <- rv$end_reason
        
        config <- switch(reason,
                         "escaped"  = list(cls   = "end-state-overlay end-escaped",
                                           title = "🚀 THE MANTICORE FLIES",
                                           body  = "The crew is free. The Captain's parents are aboard. The flotilla shrinks behind you as the Manticore punches into the Astral current. Whatever comes next — it comes on your terms."),
                         "escaped_alone" = list(cls = "end-state-overlay end-cutoff",
                                                title = "🚀 THE MANTICORE FLIES — ALONE",
                                                body  = "You made it. The ship is free. But the berths where Alistair and Victoria should be sitting are empty. You bought your freedom with something you can't get back. The Astral Sea is very quiet right now."),
                         "parents_lost" = list(cls  = "end-state-overlay end-trapped",
                                               title = "💀 NOTHING LEFT TO SAVE",
                                               body  = "Both of them are gone. Alistair. Victoria. They bought you every second they could and it wasn't enough — or you didn't spend it right. The Manticore is still out there. Whether it's worth boarding without them is a question only the Captain can answer."),
                         "captured" = list(cls   = "end-state-overlay end-captured",
                                           title = "⛓ OVERWHELMED",
                                           body  = "The guards are too many, too close, too ready. The party is surrounded. The Manticore sits at dock, untouchable. The tribunal will have more to say now."),
                         "cutoff"   = list(cls   = "end-state-overlay end-cutoff",
                                           title = "🚧 CUT OFF",
                                           body  = "They took too long. The guards looped around and sealed the docking ring. The Manticore is trapped — and so are they."),
                         "trapped"  = list(cls   = "end-state-overlay end-trapped",
                                           title = "🕸 NO WAY FORWARD",
                                           body  = "Every gangway ahead is gone. The flotilla has them. There is no forward path — only the question of what they negotiate for.")
        )
        
        div(class = config$cls,
            div(class = "end-state-title", config$title),
            tags$p(style = "color:#c8c8d8; font-style:italic; font-size:15px;", config$body),
            tags$hr(style = "border-color:#2a2a4a;"),
            tags$p(style = "font-size:12px; color:#888899;",
                   paste("Final: Steps", rv$step_count,
                         "| Failures", rv$failed_count,
                         "| Parents rescued:", rv$parents_remaining,
                         "| Loot kept:", nrow(rv$loot_log)))
        )
    })
    
} # end server


# =============================================================================
# SECTION 4: LAUNCH
# =============================================================================

# The %||% operator (null coalescing) — returns right side if left is NULL.
# We use this in a few places above. Define it here so it's available globally.
`%||%` <- function(a, b) if (!is.null(a)) a else b

shinyApp(ui = ui, server = server)