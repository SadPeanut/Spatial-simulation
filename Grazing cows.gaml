model vierkaser_grazing

global {
	// Paths of the shapefiles
    file vierkaser_file <- file("../includes/Vierkaser_total.shp");
    file hirschanger_file <- file("../includes/hirschanger.shp");
    file meadow_file <- file("../includes/meadow.shp");
    file cleared2020_file <- file("../includes/cleared2020.shp");
    file cleared2021_file <- file("../includes/cleared2021.shp");
    file cleared2022_file <- file("../includes/cleared2022.shp");
    file cleared2024_file <- file("../includes/cleared2024.shp");
    file cleared2025_file <- file("../includes/cleared2025.shp");
    
    // Putting shapefiles into Gama polygons (geometry)
    geometry vierkaser_polygon <- geometry(vierkaser_file);
    geometry hirschanger_polygon <- geometry(hirschanger_file);
    geometry meadow_polygon <- geometry(meadow_file);
    geometry cleared2020_polygon <- geometry(cleared2020_file);
    geometry cleared2021_polygon <- geometry(cleared2021_file);
    geometry cleared2022_polygon <- geometry(cleared2022_file);
    geometry cleared2024_polygon <- geometry(cleared2024_file);
    geometry cleared2025_polygon <- geometry(cleared2025_file);
    
    geometry fenced_area;
    
    // Define the simulation area as an envelope built with the shape of the main shapefile
    geometry shape <- envelope(vierkaser_file);
    float action_radius <- 50.0 #m;
    float grazing_rate <- 0.5;
    float regrowth_rate <- 0.005;
    
    // Global statistics variables
    float mean_biomass;
    float min_biomass;
    float max_biomass;
    
    // Zone names for analysis
    list<string> zone_names <- ["hirschanger", "cleared2020", "cleared2021", "cleared2022", "cleared2024", "cleared2025", "meadow"];
    
    // CSV file path for export
    string csv_output_path <- "../results/biomass_statistics.csv";
    
    init {
    	// Merging all geometries inside a Gama envelope
        fenced_area <- hirschanger_polygon + meadow_polygon + cleared2020_polygon + cleared2021_polygon + cleared2022_polygon + cleared2024_polygon + cleared2025_polygon;
        
        // Spawning the cows inside the fenced area
        create cows number: 40 {
            location <- any_location_in(fenced_area);
            speed <- 10.0;
        }
        
        // Initialize CSV file with headers
        save ["time_step", "mean_biomass", "min_biomass", "max_biomass"] to: csv_output_path format: "csv" rewrite: true;
    }
    
    // Reflex to calculate statistics each step
    reflex compute_statistics {
        list<grass> active_grass <- grass where (each.max_biomass > 0);
        
        if length(active_grass) > 0 {
            mean_biomass <- mean(active_grass collect each.biomass);
            min_biomass <- min(active_grass collect each.biomass);
            max_biomass <- max(active_grass collect each.biomass);
            
            // Save statistics to CSV
            save [cycle, mean_biomass, min_biomass, max_biomass] to: csv_output_path format: "csv" rewrite: false;
        }
    }
}

species cows skills: [moving] {
    grass best_spot;
    
    reflex move_to_best_grass {
    	// Searching all the patch of grass in a 50m radius
        list<grass> candidates <- grass at_distance(action_radius) where (each.biomass > 0);
        
        // Look into all the patch of grass to select the one with the most biomass available
        if length(candidates) > 0 {
            best_spot <- candidates[0];
            loop temp_candidate over: candidates {
                if temp_candidate.biomass > best_spot.biomass {
                    best_spot <- temp_candidate;
                }
            }
            // Go to the patch of grass selected
            do goto target: best_spot.location;
        }
    }
    
    reflex graze {
    	// Interact with the patch of grass. If there's biomass available, the cow can graze, reducing the patch's biomass by 0.5
        ask grass at_distance(1.0) {
            if self.biomass > 0 {
                self.biomass <- max(0, self.biomass - grazing_rate);
            }
        }
    }
}

grid grass cell_width: 5 cell_height: 5 {
    float max_biomass <- 0.0;
    float biomass <- 0.0;
    rgb base_color <- #black;
    string zone_name <- "outside";
    
    // Initialization of the biomass rate of every area of the simulation
    init {
        if self intersects hirschanger_polygon {
            max_biomass <- 4.0;
            biomass <- 4.0;
            base_color <- rgb(34, 102, 34);
            zone_name <- "hirschanger";
        } else if self intersects cleared2020_polygon {
            max_biomass <- 7.0;
            biomass <- 7.0;
            base_color <- rgb(0, 100, 0);
            zone_name <- "cleared2020";
        } else if self intersects cleared2021_polygon {
            max_biomass <- 6.0;
            biomass <- 6.0;
            base_color <- rgb(34, 139, 34);
            zone_name <- "cleared2021";
        } else if self intersects cleared2022_polygon {
            max_biomass <- 6.0;
            biomass <- 6.0;
            base_color <- rgb(50, 205, 50);
            zone_name <- "cleared2022";
        } else if self intersects cleared2024_polygon {
            max_biomass <- 6.0;
            biomass <- 6.0;
            base_color <- rgb(144, 238, 144);
            zone_name <- "cleared2024";
        } else if self intersects cleared2025_polygon {
            max_biomass <- 5.0;
            biomass <- 5.0;
            base_color <- rgb(200, 255, 200);
            zone_name <- "cleared2025";
        } else if self intersects meadow_polygon {
            max_biomass <- 6.0;
            biomass <- 6.0;
            base_color <- rgb(60, 179, 113);
            zone_name <- "meadow";
        }
    }
    
    rgb get_color {
        float ratio <- biomass / max_biomass;
        int r <- int(base_color.red * ratio);
        int g <- int(base_color.green * ratio);
        int b <- int(base_color.blue * ratio);
        return rgb(r, g, b);
    }
    
    reflex regrow {
        biomass <- min(max_biomass, biomass + regrowth_rate);
    }
}

experiment main_experiment type: gui {
    output {
        // 1. 2D Map display
        display "2D Map" type: 2d {
            graphics "zones" {
                ask grass {
                    if max_biomass > 0 {
                        draw shape color: get_color();
                    } else {
                        draw shape color: #black;
                    }
                }
                ask cows {
                    draw circle(5) color: #red;
                }
            }
        }
        
        // 2. Chart showing min, max, and mean biomass over time
        display "Biomass Statistics" {
            chart "Biomass Evolution (Min, Max, Mean)" type: series {
                data "Mean Biomass" value: mean_biomass color: #blue;
                data "Min Biomass" value: min_biomass color: #red;
                data "Max Biomass" value: max_biomass color: #green;
            }
        }
        
        // 3. X/Y plot: compare location of two random cows
        display "Two Cows Comparison" {
            chart "Dispertion of two cows" type: scatter x_label: "X Position" y_label: "Y Position" {
                data "Cow 1" value: [first(cows).location.x, first(cows).location.y] color: #red marker: true;
                data "Cow 2" value: [cows[1].location.x, cows[1].location.y] color: #blue marker: true;
            }
        }
        
        // Optional: Monitor display for current values
        monitor "Current Mean Biomass" value: mean_biomass;
        monitor "Current Min Biomass" value: min_biomass;
        monitor "Current Max Biomass" value: max_biomass;
        monitor "Number of Cows" value: length(cows);
        monitor "Time Step" value: cycle;
    }
}