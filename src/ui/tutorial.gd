class_name Tutorial
extends CanvasLayer
## The first minute, guided: one thing to try at a time, shown at the top of the screen, and the
## next once it has been done. It only watches what the player does and never gives an order
## itself. Shown on the first mission until it has been gone through or skipped once; the
## briefing's button turns it back on, and the choice is kept in the browser.

signal finished()

const STORAGE_KEY := "sierra-roja-tutorial"
## What to try, in order: an id, the words for mouse and keyboard, and the words for fingers.
const STEPS: Array[Array] = [
	[&"move", "Click the ground to send the Dynamiter there.", "Tap the ground to send the Dynamiter there."],
	[&"run", "Double-click to run. Careful: running boots are heard.", "Double tap to run. Careful: running boots are heard."],
	[&"crawl", "Press C to crawl. Crawling, you are seen only from close by.", "Tap Crawl. Crawling, you are seen only from close by."],
	[&"select", "Press 2, or click the Marksman, to give him the orders.", "Tap the Marksman to give him the orders."],
	[&"map", "Press M for the map: every guard and the beat he walks.", "Tap Map: every guard and the beat he walks."],
	[&"guard", "Click a guard to see what he sees: red even crawling, yellow standing.", "Tap a guard to see what he sees: red even crawling, yellow standing."],
	[&"stone", "Press T, then click a spot nearby: a stone lands there, and guards in earshot go and look.", "Tap the stone, then a spot nearby: it lands there, and guards in earshot go and look."],
	[&"pause", "Space pauses the game. Paused, you can still look around and think.", "Tap Pause. Paused, you can still look around and think."],
	[&"done", "That is all you need. The objective is at the top left; O saves and L loads. Good luck.", "That is all you need. The objective is at the top left; Save and Load are beside it. Good luck."],
]
const SKIP_TEXT := "Skip"
const DONE_TEXT := "Got it"
## Seconds the last words stay up by themselves.
const DONE_SECONDS := 15.0

static var _on := true
static var _read := false

var text_label: Label
var count_label: Label
var skip_button: Button
## Index into STEPS of what is asked for now.
var step := 0

var _input: PlayerInput
var _camera: IsoCamera
var _first: Specialist
var _done_left := DONE_SECONDS
var _over := false


## Whether the tutorial is to be shown: until it has been finished or skipped, or turned back on.
static func enabled() -> bool:
	if not _read:
		_read = true
		if OS.has_feature("web"):
			_on = str(JavaScriptBridge.eval(
					"(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % STORAGE_KEY, true)) != "off"
	return _on


static func set_enabled(value: bool) -> void:
	_read = true
	_on = value
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(function(){try{localStorage.setItem('%s','%s')}catch(e){}})()"
				% [STORAGE_KEY, "on" if value else "off"], true)


func _init() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL_DEEP, UiStyle.BRASS_BRIGHT, 2, 10))
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 64
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	count_label = Label.new()
	count_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UiStyle.label(count_label, 15, UiStyle.BRASS_BRIGHT)
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(count_label)
	text_label = Label.new()
	UiStyle.label(text_label, 16)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(440, 0)
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_label)
	skip_button = UiStyle.button(Button.new(), 14)
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skip_button.pressed.connect(end)
	row.add_child(skip_button)
	_show()


## Watches the player's input, the camera and the pair for each thing as it is done.
func setup(input: PlayerInput, camera: IsoCamera, specialists: Array[Specialist]) -> void:
	_input = input
	_camera = camera
	_first = specialists[0] if not specialists.is_empty() else null
	input.move_ordered.connect(func(_pos: Vector3, run: bool) -> void:
		did(&"move")
		if run:
			did(&"run"))
	input.selection_changed.connect(func(s: Specialist) -> void:
		if s != null and s != _first:
			did(&"select"))
	input.guard_clicked.connect(func(_g: Guard) -> void: did(&"guard"))
	input.paused_changed.connect(func(paused: bool) -> void:
		if paused:
			did(&"pause"))
	for s in specialists:
		s.acted.connect(func(what: StringName, _at: Vector3) -> void:
			if what == &"stone":
				did(&"stone"))


## The thing asked for has been done: on to the next. Anything else is let pass.
func did(id: StringName) -> void:
	if _over or STEPS[step][0] != id:
		return
	step += 1
	_show()


func _process(delta: float) -> void:
	if _over:
		return
	if _input != null and _input.selected != null and _input.selected.stance == Unit.Stance.CRAWLING:
		did(&"crawl")
	if _camera != null and _camera.map_view:
		did(&"map")
	if STEPS[step][0] == &"done":
		_done_left -= delta
		if _done_left <= 0.0:
			end()


## Takes the tutorial down for good, whether it was gone through or skipped.
func end() -> void:
	if _over:
		return
	_over = true
	set_enabled(false)
	visible = false
	finished.emit()
	queue_free()


func _show() -> void:
	var last: bool = STEPS[step][0] == &"done"
	text_label.text = STEPS[step][2 if Touch.active() else 1]
	count_label.text = "" if last else "%d/%d" % [step + 1, STEPS.size() - 1]
	count_label.visible = not last
	skip_button.text = DONE_TEXT if last else SKIP_TEXT
