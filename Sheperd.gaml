model TP5

global {
	geometry __shape__ <- square(10);

	// Sheep parameters
	int n_sheep <- 40;
	float sheep_speed <- 0.1;
	float sheep_vision_radius <- 5.0;
	float sheep_fear_distance <- 10.0;
	float sheep_cohesion_factor <- 0.3; // Réduit pour diminuer cohésion interne
	float inter_flock_attraction <- 1.5; // Nouvelle force d'attraction entre flocks
	float flock_detection_radius <- 15.0; // Rayon pour détecter autres flocks

	// Dog parameters
	int n_dogs <- 3;
	float dog_speed <- 0.15;

	// Barrier parameters
	float barrier_gap_size <- 5.0;
	geometry barrier_geometry;

	init {
		float mid_x <- world.shape.width / 2;
		float gap_start <- (world.shape.height - barrier_gap_size) / 2;
		float gap_end <- gap_start + barrier_gap_size;

		geometry barrier_top <- line([{mid_x, 0}, {mid_x, gap_start}]);
		geometry barrier_bottom <- line([{mid_x, gap_end}, {mid_x, world.shape.height}]);
		
		barrier_geometry <- barrier_top + barrier_bottom;

		create sheep number: n_sheep {
			speed <- sheep_speed;
		}
		create dog number: n_dogs {
			speed <- dog_speed;
		}
	}
}

species sheep skills:[moving] {
	geometry action_area;
	image_file icon <- image_file("../includes/sheep.png");

	// Comportement de flock (cohésion du troupeau)
	reflex flock {
		list<sheep> neighbors <- sheep at_distance sheep_vision_radius;
		list<sheep> distant_sheep <- sheep at_distance flock_detection_radius;

		point cohesion_force <- {0, 0};
		point separation_force <- {0, 0};
		point inter_flock_force <- {0, 0};

		// Cohésion locale (dans le flock proche)
		if (!empty(neighbors)) {
			cohesion_force <- (mean(neighbors collect each.location) - location) * sheep_cohesion_factor;

			// Séparation : éviter les collisions proches
			loop neighbor over: neighbors {
				float dist <- self distance_to neighbor;
				if (dist < 1.0 and dist > 0) {
					separation_force <- separation_force + (location - neighbor.location) / dist;
				}
			}
		}

		// Attraction vers les moutons plus éloignés (autres flocks)
		list<sheep> other_flock_sheep <- distant_sheep - neighbors - self;
		if (!empty(other_flock_sheep)) {
			point distant_center <- mean(other_flock_sheep collect each.location);
			inter_flock_force <- (distant_center - location) * inter_flock_attraction;
		}

		// Combiner les forces (inter-flock plus forte)
		point total_force <- cohesion_force + separation_force + inter_flock_force;

		if (norm(total_force) > 0) {
			point target_point <- location + total_force;
			target_point <- {max(0.0, min(world.shape.width, target_point.x)),
			                 max(0.0, min(world.shape.height, target_point.y))};
			
			if (barrier_geometry != nil and line([location, target_point]) intersects barrier_geometry) {
				do wander amplitude: 90.0 bounds: world.shape;
			} else {
				do goto target: target_point speed: speed;
			}
		} else {
			do wander amplitude: 90.0 bounds: world.shape;
		}
	}

	// Comportement de fuite face aux chiens
	reflex flee_from_dogs {
		list<dog> nearby_dogs <- dog at_distance sheep_vision_radius;

		if (!empty(nearby_dogs)) {
			dog closest_dog <- nearby_dogs with_min_of(self distance_to each);
			float dist_to_dog <- self distance_to closest_dog;

			if (dist_to_dog < sheep_fear_distance) {
				point flee_direction <- location - closest_dog.location;
				point flee_target <- location + flee_direction * 2;
				flee_target <- {max(0.0, min(world.shape.width, flee_target.x)),
				                max(0.0, min(world.shape.height, flee_target.y))};
				
				if (barrier_geometry != nil and line([location, flee_target]) intersects barrier_geometry) {
					do wander amplitude: 120.0 bounds: world.shape;
				} else {
					do goto target: flee_target speed: speed * 1.5;
				}
			}
		}
	}

	reflex update_actionArea {
		action_area <- circle(speed) intersection cone(heading - 45, heading + 45);
	}

	aspect default {
		draw icon size: 2;
		draw circle(sheep_vision_radius) color: #lightblue border: #blue wireframe: true;
	}
}

species dog skills:[moving] {
	geometry action_area;
	image_file icon <- image_file("../includes/dog.png");

	reflex move {
		do wander amplitude: 90.0 bounds: world.shape;
	}

	reflex avoid_barrier when: barrier_geometry != nil {
		if (self distance_to barrier_geometry < 1.0) {
			do wander amplitude: 180.0 bounds: world.shape;
		}
	}

	reflex update_actionArea {
		action_area <- circle(speed) intersection cone(heading - 45, heading + 45);
	}

	aspect default {
		draw icon size: 2;
	}
}

experiment TP5 type: gui {
	// Paramètres des moutons
	parameter "Number of sheep" var: n_sheep category: "Sheep" min: 1 max: 100;
	parameter "Sheep speed" var: sheep_speed category: "Sheep" min: 0.01 max: 1.0;
	parameter "Sheep vision radius" var: sheep_vision_radius category: "Sheep" min: 1.0 max: 20.0;
	parameter "Sheep fear distance" var: sheep_fear_distance category: "Sheep" min: 1.0 max: 20.0;
	parameter "Sheep cohesion factor" var: sheep_cohesion_factor category: "Sheep" min: 0.0 max: 1.0;
	parameter "Inter-flock attraction" var: inter_flock_attraction category: "Sheep" min: 0.0 max: 3.0;
	parameter "Flock detection radius" var: flock_detection_radius category: "Sheep" min: 5.0 max: 30.0;

	// Paramètres des chiens
	parameter "Number of dogs" var: n_dogs category: "Dog" min: 1 max: 10;
	parameter "Dog speed" var: dog_speed category: "Dog" min: 0.01 max: 1.0;

	// Paramètres de la barrière
	parameter "Barrier gap size" var: barrier_gap_size category: "Barrier" min: 2.0 max: 15.0;

	output {
		display main {
			graphics "barrier" {
				if (barrier_geometry != nil) {
					draw barrier_geometry color: #black width: 2;
				}
			}
			species sheep;
			species dog;
		}
	}
}