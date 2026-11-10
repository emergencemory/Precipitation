extends Node
class_name PhaseManager

enum SystemState {
	NONE,
	GENERATOR,
	SENSORS,
	HELM,
	WEAPONS
}
enum CrewState {
	NONE,
	SELECTED,
	INITIATIVE_ORDER,
}