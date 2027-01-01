class_name PixelView
extends Node
## Pixel-perfect low-res 3D rendering without swimming pixels.
##
## The 3D world is rendered into a small SubViewport (window / pixel_scale, plus
## a 1-texel margin) by its own camera. "Window" is in real screen pixels
## here: the UI is laid out in fewer (the project's stretch), the world is not
## held to them (_layer undoes the stretch). That camera copies the gameplay camera
## (CameraController) every frame, but its position is snapped to the texel
## grid of its own view plane, so every static object lands on exactly the same
## low-res pixels each frame - no shimmering edges, no crawling textures.
## The fraction removed by the snap is then put back when the low-res image is
## upscaled (integer factor, nearest) onto the full-res window: the image is
## shifted by that sub-texel amount, so scrolling stays perfectly smooth.
## The unsnapped gameplay camera stays in the (3D-disabled) root viewport and
## still serves mouse picking; what it sees equals the shifted image exactly.
##
## Pixel art stays stable while panning. Zooming (texel size changes) and
## rotating / tilting (the pixel grid turns) necessarily resample; once the
## motion settles the image is stable again.

## Screen pixels per low-res texel (integer upscale). Follows the camera rig's
## pixel_scale.
var pixel_scale: int = 4
## Extra texels around the image, so the sub-texel shift never shows an edge.
const MARGIN := 1
## Quantization of the camera's depth along its view axis (world units).
const DEPTH_STEP := 64.0
## Blue of the sprites' silhouettes in the outline mask (under the 0.5 that
## means "no line under it"): outline_close.gdshader bridges no gaps to
## them, so a figure's outline follows its arms and legs.
const SPRITE_MASK_BLUE := 0.25

var source: Camera3D
var rig: CameraController
var day_night: DayNightCycle
## The cloud layers shown when zoomed far out (a setting in the pause menu).
var clouds_enabled := true

var _sub: SubViewport
var _cam: Camera3D
var _rect: TextureRect
var _layer: CanvasLayer
var _cloud_material: ShaderMaterial
var _low := Vector2i.ZERO
## Outline mask: own tiny 3D world with silhouette copies of highlighted
## objects, rendered by a twin of the snapped camera. Then _close_sub fills
## its narrow gaps (outline_close.gdshader) and _outline traces that. Nested
## (mask in close in _sub), so they render in that order before the image
## each frame - the outline never lags behind it.
var _mask_sub: SubViewport
var _close_sub: SubViewport
var _close_rect: ColorRect
var _mask_cam: Camera3D
var _mask_root: Node3D
var _outline: ColorRect
var _mask_mats: Array[StandardMaterial3D] = []
## Drawn black into the mask with the outlined objects (the terrain), so
## what they hide drops out of the silhouettes (see outline_occluder.gdshader).
var outline_occluders: Array[MeshInstance3D] = []
var _occluder_mat: ShaderMaterial
## The occluders' copies in the mask (kept apart from the outlined meshes,
## so moving sprites can be outlined without rebuilding them).
var _occluder_root: Node3D
## Outlined sprites (units): [[Sprite3D, selected: bool]], set each frame;
## their flat copies in the mask follow them in _process.
var _sprite_targets: Array = []
var _sprite_root: Node3D
var _mesh_outlines := false
## The callers' own outlines (set_outlines, set_sprite_outlines) and the
## guide's (set_guide_outlines: ClickGuide's pulses, in the selected look),
## drawn together.
var _own_meshes: Array = []
## The mask's mesh copies and the meshes they copy: [copy, source] - moved
## with them every frame (_process: a boat sailing, a building bouncing).
var _mesh_pairs: Array = []
var _own_sprites: Array = []
var _guide_meshes: Array = []
var _guide_sprites: Array = []
## What a story has to look at under the cursor (set_look_outlines), in the
## hovered look.
var _look_meshes: Array = []
## Rams and trebuchets (set_engine_outlines).
var _engine_meshes: Array = []
## What a panel row under the cursor stands for (set_link_outlines: the
## farm's fields, a villager named there), in the hovered look.
var _link_meshes: Array = []
var _link_sprites: Array = []
var _top_mats := {}
## Sprite texture -> the same texture with every opaque pixel white.
var _white_textures := {}


func setup(p_rig: CameraController) -> void:
	rig = p_rig
	source = p_rig.camera
	pixel_scale = rig.pixel_scale
	# Run after the camera rig has moved this frame.
	process_priority = 100
	var root := get_viewport()
	# The root only composites the upscaled image (plus UI); it renders no 3D.
	root.disable_3d = true

	_sub = SubViewport.new()
	_sub.name = "LowRes"
	_sub.world_3d = root.find_world_3d()
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub.msaa_3d = Viewport.MSAA_DISABLED # crisp texels, no blended edges
	_sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_sub)

	_cam = Camera3D.new()
	_cam.name = "SnappedCamera"
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.current = true
	_sub.add_child(_cam)

	_close_sub = SubViewport.new()
	_close_sub.name = "OutlineClosed"
	_close_sub.disable_3d = true
	_close_sub.transparent_bg = true
	_close_sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sub.add_child(_close_sub)
	_mask_sub = SubViewport.new()
	_mask_sub.name = "OutlineMask"
	_mask_sub.own_world_3d = true
	_mask_sub.transparent_bg = true
	_mask_sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mask_sub.msaa_3d = Viewport.MSAA_DISABLED
	_mask_sub.positional_shadow_atlas_size = 0
	_close_sub.add_child(_mask_sub)
	_close_rect = ColorRect.new()
	_close_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cm := ShaderMaterial.new()
	cm.shader = preload("res://shaders/outline_close.gdshader")
	cm.set_shader_parameter("mask", _mask_sub.get_texture())
	_close_rect.material = cm
	_close_sub.add_child(_close_rect)
	_mask_cam = Camera3D.new()
	_mask_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_mask_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_mask_cam.current = true
	_mask_sub.add_child(_mask_cam)
	_mask_root = Node3D.new()
	_mask_sub.add_child(_mask_root)
	_occluder_root = Node3D.new()
	_mask_sub.add_child(_occluder_root)
	_sprite_root = Node3D.new()
	_mask_sub.add_child(_sprite_root)
	# Hovered (red), selected (green); blue added: no line under it (see
	# set_outlines).
	for col in [Color(1, 0, 0), Color(0, 1, 0), Color(1, 0, 1), Color(0, 1, 1)]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		m.disable_fog = true
		_mask_mats.append(m)
	_outline = ColorRect.new()
	_outline.name = "Outline"
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var om := ShaderMaterial.new()
	om.shader = preload("res://shaders/outline.gdshader")
	om.set_shader_parameter("mask", _close_sub.get_texture())
	_outline.material = om
	_outline.visible = false

	_layer = CanvasLayer.new()
	_layer.name = "PixelLayer"
	_layer.layer = -10 # below the vignette and the UI
	add_child(_layer)
	_rect = TextureRect.new()
	_rect.texture = _sub.get_texture()
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_rect)
	# Composite the outlines above the world so the clouds leave them legible.
	_layer.add_child(_outline)
	_cloud_material = ShaderMaterial.new()
	_cloud_material.shader = preload("res://shaders/zoom_clouds.gdshader")
	_cloud_material.set_shader_parameter("cloud_noise", FbmTexture.texture())

	root.size_changed.connect(_resize)
	_resize()


## The texel-snapped camera that renders the low-res image.
func render_camera() -> Camera3D:
	return _cam


## Adds a 3D node that follows the render camera (e.g. a screen pass).
func add_camera_child(node: Node3D) -> void:
	_cam.add_child(node)


## Pixel outlines around 3D objects: `targets` is [[Node3D, selected: bool
## (, no_base: bool)]] - every visible mesh in each one's subtree, except
## helpers that opt out with meta "no_outline" (contact shadows: flat quads
## around the base). no_base: no line along its foot (a spot peg standing
## in the ground).
## Parts hidden in the ground (outline_occluders) are left out. The mask is
## only rendered while there is an outline.
func set_outlines(targets: Array) -> void:
	_own_meshes = targets
	_build_mesh_outlines()


## Outlines a guide adds over the callers' own (ClickGuide: what to click,
## pulsing - [] takes them away): `meshes` [Node3D], `sprites` [Sprite3D],
## each in the selected look.
func set_guide_outlines(meshes: Array, sprites: Array) -> void:
	if meshes != _guide_meshes:
		_guide_meshes = meshes
		_build_mesh_outlines()
	if sprites != _guide_sprites:
		_guide_sprites = sprites
		set_sprite_outlines(_own_sprites)


## Outlines round a story's own things under the cursor (Neskon's village),
## beside the callers' own: `meshes` [Node3D], [] takes them away.
func set_look_outlines(meshes: Array) -> void:
	if meshes != _look_meshes:
		_look_meshes = meshes
		_build_mesh_outlines()

## Outlines round the rams and trebuchets selected or under the cursor
## (MapControls), beside the callers' own: `targets` as set_outlines'.
func set_engine_outlines(targets: Array) -> void:
	if targets != _engine_meshes:
		_engine_meshes = targets
		_build_mesh_outlines()


## Outlines for what a panel row under the cursor stands for (BuildingDetails:
## hover "Fields", a name), in the hovered look; [] [] takes them away.
func set_link_outlines(meshes: Array, sprites: Array) -> void:
	if meshes != _link_meshes:
		_link_meshes = meshes
		_build_mesh_outlines()
	if sprites != _link_sprites:
		_link_sprites = sprites
		set_sprite_outlines(_own_sprites)


## `mat` drawn over everything in the mask (no depth test): a flat shape
## on the ground (a farm's field hovered in its panel) shows whole, its
## outline not cut by the bumps of the ground it lies on.
func _on_top(mat: StandardMaterial3D) -> StandardMaterial3D:
	if not _top_mats.has(mat):
		var m: StandardMaterial3D = mat.duplicate()
		m.no_depth_test = true
		m.render_priority = 1
		_top_mats[mat] = m
	return _top_mats[mat]


func _build_mesh_outlines() -> void:
	for c in _mask_root.get_children():
		c.queue_free()
	_mesh_pairs.clear()
	var any := false
	var targets := _own_meshes.duplicate()
	for n: Variant in _guide_meshes:
		if is_instance_valid(n):
			targets.append([n, true])
	for n: Variant in _link_meshes:
		if is_instance_valid(n):
			targets.append([n, false])
	for n: Variant in _look_meshes:
		if is_instance_valid(n):
			targets.append([n, false])
	targets.append_array(_engine_meshes)
	for t in targets:
		if not is_instance_valid(t[0]):
			continue
		var node: Node3D = t[0]
		if not is_instance_valid(node):
			continue
		var mat: StandardMaterial3D = _mask_mats[(1 if t[1] else 0) + (2 if t.size() > 2 and t[2] else 0)]
		var stack: Array[Node] = [node]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n.has_meta("no_outline"):
				continue
			stack.append_array(n.get_children())
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null or not mi.is_visible_in_tree() or mi.is_queued_for_deletion():
				continue
			var copy := MeshInstance3D.new()
			copy.mesh = mi.mesh
			copy.material_override = _on_top(mat) if mi.has_meta("outline_on_top") else mat
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mask_root.add_child(copy)
			copy.global_transform = mi.global_transform
			_mesh_pairs.append([copy, mi])
			any = true
	_mesh_outlines = any
	_rebuild_occluders() # (the terrain may be new: called on every new map)
	_update_outline_mode()


## Pixel outlines around sprites (units) the same way: `targets` is
## [[Sprite3D, selected: bool]]. Call every frame they may change; flat
## copies of their current frames follow them in the mask (see _process).
func set_sprite_outlines(targets: Array) -> void:
	_own_sprites = targets
	_sprite_targets = targets
	if not _guide_sprites.is_empty() or not _link_sprites.is_empty():
		_sprite_targets = targets.duplicate()
		for sp: Variant in _guide_sprites:
			if is_instance_valid(sp):
				_sprite_targets.append([sp, true])
		for sp: Variant in _link_sprites:
			if is_instance_valid(sp) and not targets.any(func(t: Array) -> bool: return t[0] == sp):
				_sprite_targets.append([sp, false])
	if not _sprite_targets.is_empty() and _occluder_root.get_child_count() == 0:
		_rebuild_occluders()
	_update_outline_mode()


func _rebuild_occluders() -> void:
	for c in _occluder_root.get_children():
		c.queue_free()
	for src in outline_occluders:
		if is_instance_valid(src) and src.mesh:
			_occluder_root.add_child(_occluder(src))


## The mask is only rendered while something is outlined.
func _update_outline_mode() -> void:
	var any := _mesh_outlines or not _sprite_targets.is_empty()
	_outline.visible = any
	var mode := SubViewport.UPDATE_ALWAYS if any else SubViewport.UPDATE_DISABLED
	_mask_sub.render_target_update_mode = mode
	_close_sub.render_target_update_mode = mode


## The sprite copies take each target's current frame, flip and place.
func _sync_sprite_outlines() -> void:
	var copies := _sprite_root.get_children()
	for i in maxi(copies.size(), _sprite_targets.size()):
		var copy: Sprite3D = copies[i] if i < copies.size() else null
		if i >= _sprite_targets.size():
			copy.visible = false
			continue
		if copy == null:
			copy = Sprite3D.new()
			copy.shaded = false
			copy.double_sided = true
			copy.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			copy.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_sprite_root.add_child(copy)
		var src: Sprite3D = _sprite_targets[i][0]
		copy.visible = is_instance_valid(src) and src.is_visible_in_tree() and src.texture != null
		if not copy.visible:
			continue
		copy.texture = _white(src.texture)
		copy.material_override = Villagers.flat_material(copy.texture) # (layered as its figure)
		copy.hframes = src.hframes
		copy.vframes = src.vframes
		copy.frame = src.frame
		copy.region_enabled = src.region_enabled
		copy.region_rect = src.region_rect
		copy.flip_h = src.flip_h
		copy.flip_v = src.flip_v
		copy.centered = src.centered
		copy.offset = src.offset
		copy.pixel_size = src.pixel_size
		copy.billboard = src.billboard
		copy.global_transform = src.global_transform
		var col := _mask_mats[1 if _sprite_targets[i][1] else 0].albedo_color
		col.b = SPRITE_MASK_BLUE
		copy.modulate = col


## `tex` with every opaque pixel white (kept per texture).
func _white(tex: Texture2D) -> Texture2D:
	if _white_textures.has(tex):
		return _white_textures[tex]
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, Color(1, 1, 1, 1) if img.get_pixel(x, y).a > 0.5 else Color(0, 0, 0, 0))
	var white := ImageTexture.create_from_image(img)
	_white_textures[tex] = white
	return white


## A black copy of `src` for the mask (sharing its mesh), cutting the same
## holes if its material has any.
func _occluder(src: MeshInstance3D) -> MeshInstance3D:
	if _occluder_mat == null:
		_occluder_mat = ShaderMaterial.new()
		_occluder_mat.shader = preload("res://shaders/outline_occluder.gdshader")
	var sm := src.material_override as ShaderMaterial
	if sm and sm.get_shader_parameter("holes") != null:
		_occluder_mat.set_shader_parameter("holes", sm.get_shader_parameter("holes"))
	var copy := MeshInstance3D.new()
	copy.mesh = src.mesh
	copy.material_override = _occluder_mat
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	copy.transform = src.global_transform
	return copy


## Adds a 2D node drawn on top of the low-res 3D image, in low-res pixels
## (moves with the sub-texel shift, so it stays aligned with the world).
func add_overlay(node: Node) -> void:
	_sub.add_child(node)


func _resize() -> void:
	var win := CameraController.screen_size(get_viewport())
	# Screen pixels in place of the UI's view pixels.
	_layer.transform = Transform2D().scaled(get_viewport().get_visible_rect().size / win)
	_low = Vector2i(ceili(win.x / pixel_scale), ceili(win.y / pixel_scale))
	_sub.size = _low + Vector2i(MARGIN * 2, MARGIN * 2)
	_mask_sub.size = _sub.size
	_close_sub.size = _sub.size
	_close_rect.size = Vector2(_sub.size)
	(_close_rect.material as ShaderMaterial).set_shader_parameter("texel", Vector2.ONE / Vector2(_sub.size))
	(_outline.material as ShaderMaterial).set_shader_parameter("texel", Vector2.ONE / Vector2(_sub.size))
	_rect.size = Vector2(_sub.size) * pixel_scale
	_outline.size = _rect.size


## How far anything visible rises above / sinks below the rig (which rides
## the ground): terrain, trees, roofs - and the sun shafts, rays reaching up
## to ~75 units toward the sun.
const DEPTH_ABOVE := 90.0
const DEPTH_BELOW := 16.0


## Near / far planes just around what can be on screen. An orthographic
## image doesn't care, but the sun's shadow map is fitted to near..far (for
## orthographic cameras Godot ignores the shadow max distance): left at
## 0.05..2000 its cascades spread over air and underground, each drawing the
## trees of half the map into shadow maps. Fitted, a single map covers the
## view sharper than the old cascade did, at a fraction of the draw calls.
func _fit_depth(back: Vector3) -> void:
	var s := clampf(back.y, 0.2, 1.0) # sine of the pitch
	var c := sqrt(1.0 - s * s)
	# Flat ground from the bottom to the top of the view spans this much depth
	# on either side of the rig (half view height * cos / sin of the pitch).
	var spread := _cam.size * 0.5 * c / s
	var depth := (rig.global_position - _cam.global_position).dot(-back)
	_cam.near = maxf(depth - spread - DEPTH_ABOVE / s, 0.05)
	_cam.far = depth + spread + DEPTH_BELOW / s


## Runs after the camera rig moved (process_priority is raised in setup).
func _process(_delta: float) -> void:
	if source == null or _sub == null:
		return
	if rig.pixel_scale != pixel_scale:
		pixel_scale = rig.pixel_scale
		_resize()
	var win := CameraController.screen_size(get_viewport())
	# World units per low-res texel (the source camera spans its size over the
	# window height; the low-res image spans the same over win.y / scale texels).
	var texel := source.size * pixel_scale / maxf(win.y, 1.0)
	var xf := source.global_transform
	var right := xf.basis.x.normalized()
	var up := xf.basis.y.normalized()
	# Camera position in texels on its own view plane, snapped to the grid.
	var px := xf.origin.dot(right) / texel
	var py := xf.origin.dot(up) / texel
	var fx := px - roundf(px)
	var fy := py - roundf(py)
	# Depth along the view axis doesn't change an orthographic image, but it
	# does move depth fog - keep it on a coarse grid too (near / far follow
	# the rig, see _fit_depth).
	var back := xf.basis.z.normalized()
	var d := xf.origin.dot(back)
	var d_snapped := roundf(d / DEPTH_STEP) * DEPTH_STEP
	var origin := xf.origin - right * fx * texel - up * fy * texel + back * (d_snapped - d)
	_cam.global_transform = Transform3D(xf.basis, origin)
	_cam.size = texel * _sub.size.y
	_fit_depth(back)
	_mask_cam.global_transform = _cam.global_transform
	_mask_cam.size = _cam.size
	_mask_cam.near = _cam.near
	_mask_cam.far = _cam.far
	if not _sprite_targets.is_empty() or _sprite_root.get_child_count() > 0:
		_sync_sprite_outlines()
	# Outlined meshes that move (runs after them: process_priority).
	for pair: Array in _mesh_pairs:
		var src: Variant = pair[1]
		if is_instance_valid(src) and is_instance_valid(pair[0]):
			(pair[0] as Node3D).global_transform = (src as Node3D).global_transform
			(pair[0] as Node3D).visible = (src as Node3D).is_visible_in_tree()
	# Put the snapped-off fraction back on screen. The true camera sits
	# (fx, fy) texels right/up of the snapped one, so the image moves left/down.
	# And center it on the window as the source camera's view is: it spans
	# whole texels (rounded up), so it overhangs the window a little - split
	# that overhang to both sides, or the world sits a few pixels off from where
	# the source camera projects it (bubbles placed with it miss the grid).
	var overhang := Vector2(_low * pixel_scale) - win
	_rect.position = Vector2(-(MARGIN + fx), -(MARGIN - fy)) * pixel_scale - overhang * 0.5
	_outline.position = _rect.position

	var cloud_amount := rig.far_zoom_blend() if clouds_enabled else 0.0
	var material := _cloud_material if cloud_amount > 0.0 else null
	if _rect.material != material:
		_rect.material = material
	if material:
		# The shader projects the snapped view onto cloud layers at several heights.
		var slope := Vector2(back.x, back.z) / back.y
		var ground_center := Vector2(origin.x, origin.z) - slope * origin.y
		# Anchor the dither pattern to the snapped view plane when panning.
		var pixel_origin := Vector2(roundf(px), -roundf(py)) - Vector2(_sub.size) * 0.5
		_cloud_material.set_shader_parameter("amount", cloud_amount)
		_cloud_material.set_shader_parameter("night", day_night.night if day_night else 0.0)
		_cloud_material.set_shader_parameter("pixel_origin", pixel_origin)
		_cloud_material.set_shader_parameter("ground_center", ground_center)
		_cloud_material.set_shader_parameter("height_slope", slope)
		_cloud_material.set_shader_parameter("cloud_right", Vector2(right.x, right.z) * texel * _sub.size.x)
		_cloud_material.set_shader_parameter("cloud_down", (slope * up.y - Vector2(up.x, up.z)) * _cam.size)
