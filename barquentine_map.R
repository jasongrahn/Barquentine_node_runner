# =============================================================================
# barquentine_map.R
#
# MAP RENDER MODULE — Barquentine Jailbreak Chase App
#
# This file handles everything visual about the chase map:
#   - Translating the node/edge data into a ggplot2 drawing
#   - Wrapping that plot with plotly so Shiny can receive click events
#   - Defining the visual "state" system (what makes a node look current,
#     visited, available, or blocked)
#
# For learning readers:
#   The core concept here is SEPARATION OF CONCERNS. This file only knows
#   how to DRAW a map given some state. It does not know what happens when
#   you click a node — that logic stays in the Shiny server (app.R).
#   This file exports one main function: build_chase_map()
#
# Dependencies (must be loaded before sourcing this file):
#   library(ggplot2)
#   library(plotly)
#   library(dplyr)
#   source("barquentine_data.R")   # for nodes and edges tibbles
# =============================================================================

library(ggplot2)
library(plotly)
library(dplyr)


# =============================================================================
# SECTION 1: VISUAL DESIGN CONSTANTS
#
# All colours and sizes in one place. If you want to retheme the map,
# change values here — nothing else needs to touch.
# =============================================================================

MAP_THEME <- list(
    
    # --- Background / canvas ---
    bg_colour       = "#0d0d1a",   # Deep navy — the Astral Sea at night
    panel_bg        = "#0d0d1a",
    grid_colour     = "transparent",
    
    # --- Edge colours by status ---
    edge_open       = "#4a6fa5",   # Steel blue — a passable gangway
    edge_difficult  = "#c8a227",   # Amber warning — unstable footing
    edge_broken     = "#8b1a1a",   # Dark crimson — collapsed, impassable
    edge_width_open = 1.8,
    edge_width_broken = 1.2,       # Thinner broken lines feel more fragile
    
    # --- Node fill colours by state ---
    # A node can be in one of five states at any time:
    #   "start"     = The Brig (always rendered distinctly)
    #   "end"       = The Manticore (always rendered distinctly)
    #   "current"   = Where the party is RIGHT NOW
    #   "visited"   = Already traversed; behind the party
    #   "available" = Reachable from current position (open edges)
    #   "locked"    = Not reachable right now (not adjacent or path broken)
    node_start      = "#8b1a1a",   # Dark red — the Brig; danger, confinement
    node_end        = "#1a5c38",   # Dark green — freedom, the Manticore
    node_current    = "#f0c040",   # Bright gold — YOU ARE HERE
    node_visited    = "#3d3d5c",   # Muted purple — behind you, in the past
    node_available  = "#4a6fa5",   # Steel blue — reachable; invites a decision
    node_locked     = "#1e1e2e",   # Near-black — not accessible right now
    
    # --- Node border colours ---
    border_start    = "#cc2222",
    border_end      = "#22aa66",
    border_current  = "#ffd700",   # Gold ring; must stand out clearly
    border_visited  = "#555577",
    border_available= "#6a8fc5",
    border_locked   = "#2a2a3e",
    
    # --- Node size ---
    # Reduced from 18/22 to 10/13 so nodes don't overlap on screen
    node_size_regular  = 10,
    node_size_terminal = 13,       # Start and end nodes slightly larger
    
    # --- Label styling ---
    label_colour_light = "#e8e8f0",   # For dark-background nodes
    label_colour_dark  = "#0d0d1a",   # For bright nodes (current)
    label_size         = 3.0,
    label_size_terminal= 3.4,
    
    # --- Broken edge cross-hatch marker ---
    broken_x_colour = "#cc2222",
    broken_x_size   = 3.5
)


# =============================================================================
# SECTION 2: STATE CLASSIFIER
#
# Given the current session state, this function assigns each node
# a visual state string: "start" | "end" | "current" | "visited" |
# "available" | "locked"
#
# Parameters:
#   node_id        (int)    — the id of the node to classify
#   current_node   (int)    — which node the party is on right now
#   visited_nodes  (int[])  — vector of node ids already traversed
#   current_edges  (tibble) — the edges tibble, with current status column
#                             (may have broken/difficult edges mid-session)
# =============================================================================

# --- classify_node_state() ---
# Assigns each node a visual state string for rendering.
#
# States:
#   "start"     = The Brig (fixed)
#   "end"       = The Manticore (fixed)
#   "current"   = Party's present location (gold)
#   "visited"   = Already traversed; clickable for backward movement (muted purple)
#   "available" = Open forward/lateral edge from current node (steel blue)
#   "locked"    = Not reachable in any direction right now (near-black)
#
# Note: visited nodes are intentionally left as "visited" state visually,
# not promoted to "available". Their muted purple colour communicates
# "you've been here" — players know they can go back, but it doesn't
# visually shout for attention the way an unvisited available node does.

classify_node_state <- function(node_id, current_node, visited_nodes, current_edges) {
    
    this_node <- nodes |> filter(id == node_id)
    
    if (this_node$is_start) return("start")
    if (this_node$is_end)   return("end")
    if (node_id == current_node) return("current")
    if (node_id %in% visited_nodes) return("visited")   # clickable backward; muted visual
    
    reachable_ids <- current_edges |>
        filter(from == current_node, status == "open") |>
        pull(to)
    
    if (node_id %in% reachable_ids) return("available")
    
    return("locked")
}


# =============================================================================
# SECTION 3: MAP DATA BUILDER
#
# Prepares two enriched tibbles — one for nodes, one for edges — with all
# the visual properties attached. These feed directly into ggplot2 geoms.
#
# Parameters:
#   current_node   (int)    — current party position
#   visited_nodes  (int[])  — ids of already-traversed nodes
#   current_edges  (tibble) — edges with live status column
#
# Returns a list: list(plot_nodes = ..., plot_edges = ...)
# =============================================================================

build_map_data <- function(current_node, visited_nodes, current_edges) {
    
    # --- Enrich node data ---
    # For each node, compute its visual state, then look up colours/sizes.
    
    plot_nodes <- nodes |>
        rowwise() |>
        mutate(
            # Classify each node using the function above
            state = classify_node_state(id, current_node, visited_nodes, current_edges),
            
            # Node fill colour based on state
            fill_colour = case_when(
                state == "start"     ~ MAP_THEME$node_start,
                state == "end"       ~ MAP_THEME$node_end,
                state == "current"   ~ MAP_THEME$node_current,
                state == "visited"   ~ MAP_THEME$node_visited,
                state == "available" ~ MAP_THEME$node_available,
                state == "locked"    ~ MAP_THEME$node_locked
            ),
            
            # Border/stroke colour
            border_colour = case_when(
                state == "start"     ~ MAP_THEME$border_start,
                state == "end"       ~ MAP_THEME$border_end,
                state == "current"   ~ MAP_THEME$border_current,
                state == "visited"   ~ MAP_THEME$border_visited,
                state == "available" ~ MAP_THEME$border_available,
                state == "locked"    ~ MAP_THEME$border_locked
            ),
            
            # Size: terminal nodes slightly larger
            point_size = if_else(is_start | is_end, MAP_THEME$node_size_terminal, MAP_THEME$node_size_regular),
            
            # Label text colour: bright for dark nodes, dark for bright node (current)
            label_col = if_else(state == "current", MAP_THEME$label_colour_dark, MAP_THEME$label_colour_light),
            
            # Label size: terminal nodes slightly larger
            lbl_size = if_else(is_start | is_end, MAP_THEME$label_size_terminal, MAP_THEME$label_size),
            
            # Tooltip — shows only the node name on hover to keep it minimal.
            # The description lives in 'text' but we trim it here so the hover
            # popup doesn't obscure the map. Full descriptions appear in the
            # encounter panel after a roll is confirmed.
            tooltip_text = label
        ) |>
        ungroup()
    
    # --- Enrich edge data ---
    # Join edge endpoints to node coordinates so we can draw line segments.
    # Each edge needs x_start, y_start, x_end, y_end pulled from the nodes table.
    
    node_coords <- nodes |> select(id, x, y)
    
    plot_edges <- current_edges |>
        left_join(node_coords, by = c("from" = "id")) |>
        rename(x_start = x, y_start = y) |>
        left_join(node_coords, by = c("to" = "id")) |>
        rename(x_end = x, y_end = y) |>
        mutate(
            # Line colour based on edge status
            line_colour = case_when(
                status == "open"      ~ MAP_THEME$edge_open,
                status == "difficult" ~ MAP_THEME$edge_difficult,
                status == "broken"    ~ MAP_THEME$edge_broken
            ),
            
            # Line width — broken edges drawn thinner for visual distinction
            line_width = if_else(status == "broken", MAP_THEME$edge_width_broken, MAP_THEME$edge_width_open),
            
            # Line type — broken edges get a dashed line to reinforce impassability
            line_type = if_else(status == "broken", "dashed", "solid"),
            
            # Midpoint coordinates — used to place a red X on broken edges
            x_mid = (x_start + x_end) / 2,
            y_mid = (y_start + y_end) / 2
        )
    
    list(plot_nodes = plot_nodes, plot_edges = plot_edges)
}


# =============================================================================
# SECTION 4: GGPLOT MAP BUILDER
#
# Takes the enriched data from build_map_data() and produces a ggplot2 object.
# We then wrap this with ggplotly() to get Shiny click interactivity.
#
# The layering order matters in ggplot2 — later layers draw on top:
#   1. Edges (lines) — drawn first so nodes cover their endpoints
#   2. Broken edge X markers — on top of broken lines
#   3. Node circles (filled points with borders)
#   4. Node labels
# =============================================================================

build_chase_map <- function(current_node, visited_nodes, current_edges) {
    
    # Build the enriched data
    map_data <- build_map_data(current_node, visited_nodes, current_edges)
    pn <- map_data$plot_nodes   # enriched nodes tibble
    pe <- map_data$plot_edges   # enriched edges tibble
    
    # Separate broken edges for the X-marker layer
    broken_edges <- pe |> filter(status == "broken")
    
    # --- Construct the ggplot ---
    p <- ggplot() +
        
        # ── LAYER 1: Edge lines ──────────────────────────────────────────────────
        # geom_segment draws a line from (x, y) to (xend, yend).
        # We map colour and linetype from our pre-computed columns.
        # The 'data' argument lets each geom use a different tibble.
        # Note: we use aes() with strings (aes_string is deprecated in ggplot2 v3+)
        # by referring directly to column names inside aes().
        geom_segment(
            data = pe,
            aes(x = x_start, y = y_start, xend = x_end, yend = y_end,
                colour = I(line_colour),        # I() tells ggplot "use this value as-is"
                linewidth = I(line_width),       # not a scale mapping — literal values
                linetype = I(line_type)),
            lineend = "round"                   # rounded segment ends look cleaner
        ) +
        
        # ── LAYER 2: Broken edge X markers ──────────────────────────────────────
        # A small red "×" at the midpoint of each broken gangway.
        # This makes it instantly clear the path is gone — not just hard to see.
        # We use geom_text with the unicode × character rather than a shape.
        {if (nrow(broken_edges) > 0)
            geom_text(
                data = broken_edges,
                aes(x = x_mid, y = y_mid, label = "✕"),
                colour = MAP_THEME$broken_x_colour,
                size   = MAP_THEME$broken_x_size,
                fontface = "bold"
            )
            else
                geom_blank()   # placeholder layer if no broken edges yet
        } +
        
        # ── LAYER 3: Node circles ─────────────────────────────────────────────────
        # Two geom_point calls, stacked: the outer one creates the border ring,
        # the inner one fills the node. This mimics a "stroke" effect.
        
        # Outer ring (border)
        geom_point(
            data = pn,
            aes(x = x, y = y,
                colour = I(border_colour),
                size   = I(point_size + 3.5)),   # slightly larger than fill
            shape = 21,       # shape 21 = filled circle; stroke visible
            fill  = "transparent",
            stroke = 1.5
        ) +
        
        # Inner fill
        geom_point(
            data = pn,
            aes(x = x, y = y,
                fill  = I(fill_colour),
                size  = I(point_size),
                text  = tooltip_text),           # 'text' aesthetic used by plotly tooltip
            shape  = 21,
            colour = "transparent"              # no outline — border ring handles that
        ) +
        
        # ── LAYER 4: Node labels ──────────────────────────────────────────────────
        # Short label text centred on each node.
        # vjust pushes text slightly below centre so it sits in the lower half
        # of the node circle, giving a cleaner look.
        geom_text(
            data = pn,
            aes(x = x, y = y, label = label,
                colour = I(label_col),
                size   = I(lbl_size)),
            vjust  = 0.4,
            fontface = "bold",
            family = "sans"
        ) +
        
        # ── LEGEND / THEME ────────────────────────────────────────────────────────
        annotate("text",
                 x = -1.8, y = -11.5,
                 label = "● Current  ● Available  ● Visited  ● Brig  ● Manticore  ✕ Broken  ⚠ Exposed",
                 colour = "#888899", size = 2.2, hjust = 0) +
        
        # Diagonal layout bounds: x -2 to 27, y -12 to 14.
        # ratio = 0.6 keeps the diagonal from squashing — the canvas is taller
        # relative to its width than the old horizontal layout.
        coord_fixed(ratio = 0.6,
                    xlim = c(-2, 27),
                    ylim = c(-12, 14),
                    expand = FALSE) +
        
        # Strip all default ggplot2 chrome — axes, grid, background.
        # We want a dark canvas with only the map visible.
        theme_void() +
        theme(
            plot.background  = element_rect(fill = MAP_THEME$bg_colour, colour = NA),
            panel.background = element_rect(fill = MAP_THEME$bg_colour, colour = NA),
            legend.position  = "none",
            plot.margin      = margin(20, 20, 20, 20)   # breathing room on all sides
        )
    
    # ── CONVERT TO PLOTLY ──────────────────────────────────────────────────────
    # ggplotly() wraps the ggplot in a plotly interactive widget.
    # tooltip = "text" tells plotly to show ONLY the 'text' aesthetic on hover,
    # not the default x/y/fill coordinates (which would be confusing).
    #
    # The source = "chase_map" argument is critical for Shiny:
    # it tags this specific plot so the server can listen to clicks on it
    # using event_data("plotly_click", source = "chase_map")
    # WITHOUT accidentally catching clicks from other plotly charts.
    
    plotly_map <- ggplotly(p, tooltip = "text", source = "chase_map") |>
        
        # plotly layout overrides — these settings clean up the plotly chrome
        # (the toolbar, the hover mode, the default white background)
        layout(
            paper_bgcolor = MAP_THEME$bg_colour,
            plot_bgcolor  = MAP_THEME$bg_colour,
            hoverlabel    = list(
                bgcolor   = "#1a1a2e",
                font      = list(color = "#e8e8f0", size = 13)
            ),
            xaxis = list(visible = FALSE, fixedrange = TRUE),
            yaxis = list(visible = FALSE, fixedrange = TRUE),
            
            # No counter annotations here — counters live in the top-right panel.
            # Only annotation retained: ⚠ markers on exposed short-path nodes so
            # players can see the roll modifier warning directly on the map.
            annotations = lapply(
                which(nodes$roll_modifier > 0),
                function(i) list(
                    x         = nodes$x[i],
                    y         = nodes$y[i] + 1.2,
                    xref      = "x", yref = "y",
                    text      = paste0("<b>⚠ +", nodes$roll_modifier[i], "</b>"),
                    showarrow = FALSE,
                    font      = list(size = 11, color = "#c8a227"),
                    align     = "center"
                )
            )
        ) |>
        
        # event_register tells Shiny/plotly to listen for click events on this plot.
        # Without this line, the 'plotly_click' event is never fired to the server
        # and node selection doesn't work. This was the source of the console warning.
        event_register("plotly_click") |>
        
        # Remove the plotly toolbar
        config(displayModeBar = FALSE, staticPlot = FALSE)
    
    plotly_map
}


# =============================================================================
# SECTION 5: CLICK RESOLVER
#
# When plotly fires a click event in Shiny, it returns a list with the
# x/y coordinates of the click. We need to translate those coordinates
# back to a node id.
#
# plotly click events look like: list(x = 5, y = 0.2, ...)
# We find the nearest node within a tolerance radius.
#
# Parameters:
#   click_data    (list)   — the output of event_data("plotly_click", ...)
#   current_edges (tibble) — live edge tibble, to validate the click target
#   current_node  (int)    — current party position
#
# Returns:
#   An integer node id if a valid clickable node was found, or NA otherwise.
#   A node is "clickable" if it is AVAILABLE (connected by an open edge from
#   current_node). All other states are not selectable.
# =============================================================================

resolve_map_click <- function(click_data, current_edges, current_node, visited_nodes = integer(0)) {
    
    if (is.null(click_data)) return(NA_integer_)
    
    click_x <- click_data$x
    click_y  <- click_data$y
    
    if (is.null(click_x) || is.null(click_y)) return(NA_integer_)
    
    distances <- nodes |>
        mutate(dist = sqrt((x - click_x)^2 + (y - click_y)^2))
    
    CLICK_TOLERANCE <- 1.2
    
    nearest <- distances |>
        filter(dist <= CLICK_TOLERANCE) |>
        slice_min(dist, n = 1)
    
    if (nrow(nearest) == 0) return(NA_integer_)
    
    candidate_id <- nearest$id
    
    if (candidate_id == current_node) return(NA_integer_)
    
    # A node is clickable only if there is an open edge from current node to it.
    # This covers both main-route forward moves AND lateral cross-connections.
    # The lateral edges (E15-E26) give players creative long-path options like
    # Bilge → Cargo → Mess → Chain → Powder → Armory without needing
    # backward movement. Every step still costs a step counter increment.
    available_ids <- current_edges |>
        filter(from == current_node, status == "open") |>
        pull(to)
    
    if (candidate_id %in% available_ids) return(as.integer(candidate_id))
    
    return(NA_integer_)
}


# =============================================================================
# SECTION 6: QUICK VISUAL TEST
#
# When this file is run standalone (not sourced from app.R), this block
# renders a static preview of the initial map state and saves it as a PNG.
# This lets us check the layout without launching a full Shiny app.
#
# The if (sys.nframe() == 0) check is an R idiom meaning
# "only run this code if the file was called directly, not sourced."
# =============================================================================

if (sys.nframe() == 0) {
    message("Running standalone map preview...")
    
    # Source data layer to get nodes, edges, and helper functions
    source("barquentine_data.R")
    
    # Simulate a partial session state for the preview:
    #   - Party is at node 4 (Cargo Hold), having come from node 1
    #   - The upper short route edge E02 is broken (dramatic!)
    #   - Two steps taken, one failed encounter so far
    test_edges <- edges |>
        mutate(status = if_else(edge_id == "E02", "broken", status))
    
    preview_map <- build_chase_map(
        current_node  = 4,
        visited_nodes = c(1),
        current_edges = test_edges
    )
    
    # Save as a static HTML snapshot for review
    # (plotly widgets are interactive HTML; a static PNG requires webshot)
    htmlwidgets::saveWidget(preview_map, "map_preview.html", selfcontained = TRUE)
    message("Map preview saved to map_preview.html — open in a browser to inspect.")
}