@tool
class_name BoatyardStyle
extends BuildingStyle
## Boatyard: the boatwright's (Buildings.CRAFTS), its shape in
## boatyard_gen.gd: a crooked walk round one basin, a shed under an old boat.

@export_group("Yard")
## The yard's size follows from its parts (across: shed arm, berth, stocks,
## open arm; front to back: bank, back of the walk, berth, gangway). Model units before the style's scale (2: one model unit is
## 2 * cell_size / 6 * Village.SCALE world units, ~3.6 on Aremol).
## The trodden bank at the back, before the water starts.
@export_range(0.15, 0.6, 0.01) var bank_depth := 0.24
## Height of the plank decks above the bank.
@export_range(0.03, 0.25, 0.01) var deck_height := 0.09
## The open arm (the boatwright's way, reed stacks and tools).
@export_range(0.2, 0.6, 0.01) var arm_width := 0.34
## The gangway out of the shed arm at the front.
@export_range(0.0, 0.6, 0.01) var gangway_length := 0.12
@export_group("Slip")
## The open berth where finished boats lie: as wide as the war boat's hull
## as Boats draws it (beam 0.45 here; its oars may rest across the decks), and
## long enough for most of it (2.67 here): bow and stern may stick out past
## the mouth (the user, 2026-12-17: "It's okay if the boat sticks out").
@export_range(0.5, 2.0, 0.01) var berth_width := 0.6
@export_range(1.0, 4.0, 0.01) var berth_length := 1.6
## The stocks beside it, the hull on its trestles.
@export_range(0.4, 1.2, 0.01) var build_bay := 0.42
@export_group("Hull")
## The trestles for the hull being built.
@export_range(0.4, 3.0, 0.01) var hull_length := 1.2
@export_range(0.14, 0.6, 0.01) var hull_beam := 0.3
@export_group("Shed")
## The shed down the left arm: its deck's width (across), its length (from
## the back pier out), post height.
@export_range(0.25, 0.8, 0.01) var shed_width := 0.34
@export_range(0.5, 3.0, 0.01) var shed_length := 1.0
@export_range(0.25, 0.7, 0.01) var post_height := 0.3
@export_group("Water")
## Reeds round the slip's rim.
@export_range(0, 40) var reeds := 14
