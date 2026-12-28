package modcharting;

import game.SoundGroup;
import math.TweenGraph;
import lime.utils.Assets;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.util.FlxAxes;
import flixel.math.FlxPoint;
import flixel.addons.ui.FlxUIButton;
import flixel.addons.ui.Anchor;
import flixel.tweens.FlxEase;
import haxe.Json;
import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import flixel.graphics.FlxGraphic;
import flixel.addons.display.FlxBackdrop;
import flixel.tweens.FlxTween;
import flixel.text.FlxText;
import flixel.FlxObject;
import openfl.geom.Rectangle;
import openfl.display.BitmapData;
import flixel.util.FlxColor;
import flixel.math.FlxMath;
import flixel.FlxSprite;
import flixel.util.FlxSort;
import flixel.util.FlxTimer;
import utilities.Options;
#if (flixel < "5.3.0")
import flixel.system.FlxSound;
#else
import flixel.sound.FlxSound;
#end
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.ui.FlxButton;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUICheckBox;
import flixel.text.FlxInputText;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUISlider;
import flixel.addons.ui.FlxUITabMenu;
import flixel.util.FlxDestroyUtil;
import flixel.addons.transition.FlxTransitionableState;
#if LEATHER
import states.PlayState;
import game.SongLoader;
import game.SongLoader.Section as SwagSection;
import game.Note;
import ui.FlxScrollableDropDownMenu as FlxUIDropDownMenu; // im lazy sue me
import game.Conductor;
import utilities.CoolUtil;
import game.StrumNote;
import game.Character;
import game.StageGroup;
import utilities.NoteVariables;
import states.LoadingState;
import states.MusicBeatState;
import substates.MusicBeatSubstate;
import shaders.ColorSwap;
#elseif (PSYCH && PSYCHVERSION >= "0.7")
import flixel.addons.ui.FlxUIDropDownMenu;
import backend.Section.SwagSection;
import backend.MusicBeatSubstate;
import objects.Note;
import objects.StrumNote;
import backend.Song;
#else
import Section.SwagSection;
import Song;
import MusicBeatSubstate;
#end
import modcharting.*;
import modcharting.PlayfieldRenderer.StrumNoteType;
import modcharting.Modifier;
import modcharting.ModchartFile;
import modcharting.LanePathRenderer;		
using StringTools;
using utilities.BackgroundUtil;

class ModchartEditorEvent extends FlxSprite {
	#if (PSYCH || LEATHER)
	public var data:Array<Dynamic>;
	public var overrideBeatTime:Null<Float> = null;

	public function new(data:Array<Dynamic>) {
		this.data = data;
		super(-300, 0);
		loadGraphic(Paths.gpuBitmap('charter/eventSprite'));
		setGraphicSize(ModchartEditorState.gridSize, ModchartEditorState.gridSize);
		updateHitbox();
		antialiasing = Options.getData("antialiasing");
	}

	public inline function getBeatTime():Float {
		if (overrideBeatTime != null)
			return overrideBeatTime;
		var t:Dynamic = data[ModchartFile.EVENT_DATA][ModchartFile.EVENT_TIME];
		if (Std.isOfType(t, String)) {
			var tStr:String = t;
			var parts = ModchartUtil.splitArgs(tStr);
			var v = ModchartUtil.resolveNumeric(parts.length > 0 ? parts[0] : tStr);
			return Math.isNaN(v) ? 0 : v;
		}
		return t;
	}
	#end
}

#if (PSYCH || LEATHER)
class ModchartEditorState extends #if (PSYCH && PSYCHVERSION >= "0.7") backend.MusicBeatState #else MusicBeatState #end
{
	public var hasUnsavedChanges:Bool = false;

	override function closeSubState() {
		persistentUpdate = true;
		super.closeSubState();
	}

	#if LEATHER
	/*public var curDecStep:Float = 0;
		public var curDecBeat:Float = 0;

		override public function updateBeat():Void {
			curBeat = Math.floor(curStep / Conductor.timeScale[1]);
			curDecBeat = curDecStep / Conductor.timeScale[1];
		}

		override public function updateCurStep():Void {
			var lastChange:BPMChangeEvent = {
				stepTime: 0,
				songTime: 0,
				bpm: 0
			}
			for (i in 0...Conductor.bpmChangeMap.length) {
				if (Conductor.songPosition >= Conductor.bpmChangeMap[i].songTime)
					lastChange = Conductor.bpmChangeMap[i];
			}

			var dumb:TimeScaleChangeEvent = {
				stepTime: 0,
				songTime: 0,
				timeScale: [4, 4]
			};

			var lastTimeChange:TimeScaleChangeEvent = dumb;

			for (i in 0...Conductor.timeScaleChangeMap.length) {
				if (Conductor.songPosition >= Conductor.timeScaleChangeMap[i].songTime)
					lastTimeChange = Conductor.timeScaleChangeMap[i];
			}

			if (lastTimeChange != dumb)
				Conductor.timeScale = lastTimeChange.timeScale;

			var multi:Float = 1;

			if (FlxG.state == PlayState.instance)
				multi = PlayState.songMultiplier;

			Conductor.recalculateStuff(multi);

			var shit = (Conductor.songPosition - lastChange.songTime) / Conductor.stepCrochet;
			curStep = lastChange.stepTime + Math.floor(shit);
			curDecStep = lastChange.stepTime + shit;

			updateBeat();
	}*/
	public var ui_settings:Array<String>;
	public var mania_size:Array<String>;
	public var mania_offset:Array<String>;
	public var mania_gap:Array<String>;
	public var types:Array<String>;

	public var arrow_Configs:Map<String, Array<String>> = new Map<String, Array<String>>();
	public var type_Configs:Map<String, Array<String>> = new Map<String, Array<String>>();
	public var arrow_Type_Sprites:Map<String, FlxFramesCollection> = [];
	#end

	public static function getBPMFromSeconds(time:Float) {
		#if PSYCH
		return Conductor.getBPMFromSeconds(time);
		#else
		var lastChange:BPMChangeEvent = {
			stepTime: 0,
			songTime: 0,
			bpm: Conductor.bpm,
		}
		for (i in 0...Conductor.bpmChangeMap.length) {
			if (time >= Conductor.bpmChangeMap[i].songTime)
				lastChange = Conductor.bpmChangeMap[i];
		}

		return lastChange;
		#end
	}

	// pain
	// tried using a macro but idk how to use them lol
	public static var modifierList:Array<Class<Modifier>> = [
		// Basic Modifiers with no curpos math
		XModifier,
		XMModifier,
		YModifier,
		YDModifier,
		ZModifier,
		PitchModifier,
		YawModifier,
		ConfusionModifier,
		AngleXModifier,
		AngleYModifier,
		NoteRotXModifier,
		NoteRotYModifier,
		PlayfieldRotModifier,
		ExpandModifier,
		CenteredModifier,
		RandomVanishModifier,
		RandomSpeedModifier,
		LaneStepZModifier,
		CameraModifier,
		MiniModifier,
		ScaleModifier,
		ScaleXModifier,
		ScaleYModifier,
		SkewModifier,
		SkewXModifier,
		SkewYModifier,
		// Modifiers with curpos math!!!
		// Drunk Modifiers
		DrunkXModifier,
		DrunkYModifier,
		DrunkZModifier,
		DrunkAngleModifier,
		DrunkYawModifier,
		DrunkPitchModifier,
		TanDrunkXModifier,
		TanDrunkYModifier,
		TanDrunkZModifier,
		TanDrunkAngleModifier,
		CosecantXModifier,
		CosecantYModifier,
		CosecantZModifier,
		SchmovinDrunkXModifier,
		SchmovinDrunkYModifier,
		SchmovinDrunkZModifier,
		// Tipsy Modifiers
		TipsyXModifier,
		TipsyYModifier,
		TipsyZModifier,
		SchmovinTipsyXModifier,
		SchmovinTipsyYModifier,
		SchmovinTipsyZModifier,
		// Wave Modifiers
		WaveXModifier,
		WaveYModifier,
		WaveZModifier,
		WaveAngleModifier,
		TanWaveXModifier,
		TanWaveYModifier,
		TanWaveZModifier,
		TanWaveAngleModifier,
		WiggleXModifier,
		WiggleYModifier,
		WiggleZModifier,
		InfiniteFormModifier,
		// Scroll Modifiers
		ReverseModifier,
		CrossModifier,
		SplitModifier,
		AlternateModifier,
		SpeedModifier,
		BoostModifier,
		BrakeModifier,
		BoomerangModifier,
		WaveingModifier,
		SustainTrapezoidModifier,
		SustainConnectModifier,
		TwirlModifier,
		RollModifier,
		// Stealth Modifiers
		StealthModifier,
		NoteStealthModifier,
		LaneStealthModifier,
		SuddenModifier,
		HiddenModifier,
		VanishModifier,
		BlinkModifier,
		// Path Modifiers
		IncomingAngleModifier,
		InvertSineModifier,
		DizzyModifier,
		TordnadoModifier,
		EaseCurveModifier,
		EaseCurveXModifier,
		EaseCurveYModifier,
		EaseCurveZModifier,
		EaseCurveAngleModifier,
		BounceXModifier,
		BounceYModifier,
		BounceZModifier,
		StrumBounceXModifier,
		StrumBounceYModifier,
		StrumBounceZModifier,
		HopModifier,
		BumpyModifier,
		BeatXModifier,
		BeatYModifier,
		BeatZModifier,
		ShrinkModifier,
		ZigZagModifier,
		//SquareModifier,
		SawtoothModifier,
		DigitalModifier,
		SpiralXModifier,
		SpiralYModifier,
		SpiralZModifier,
		RingModifier,
		TrailModifier,
		CopySpriteModifier,
		CopyStrumModifier,
		WormModifier,
		// Target Modifiers
		RotateModifier,
		StrumLineRotateModifier,
		JumpTargetModifier,
		LanesModifier,
		// Notes Modifiers
		TimeStopModifier,
		JumpNotesModifier,
		NotesModifier,
		// Misc Modifiers
		StrumsModifier,
		InvertModifier,
		FlipModifier,
		JumpModifier,
		StrumAngleModifier,
		EaseXModifier,
		EaseYModifier,
		EaseZModifier,
		ShakyNotesModifier,
		ArrowPath,
		ColorTransformRed,
		ColorTransformGreen,
		ColorTransformBlue,
		ColorTransformRainbow,
		ColorFillModifier,
		ColorFillRainbow,
	];
	
	public static var easeList:Array<String> = [
		"backIn",
		"backInOut",
		"backOut",
		"bounceIn",
		"bounceInOut",
		"bounceOut",
		"circIn",
		"circInOut",
		"circOut",
		"cubeIn",
		"cubeInOut",
		"cubeOut",
		"elasticIn",
		"elasticInOut",
		"elasticOut",
		"expoIn",
		"expoInOut",
		"expoOut",
		"linear",
		"quadIn",
		"quadInOut",
		"quadOut",
		"quartIn",
		"quartInOut",
		"quartOut",
		"quintIn",
		"quintInOut",
		"quintOut",
		"sineIn",
		"sineInOut",
		"sineOut",
		"smoothStepIn",
		"smoothStepInOut",
		"smoothStepOut",
		"smootherStepIn",
		"smootherStepInOut",
		"smootherStepOut",
	];

	// used for indexing
	public static inline final MOD_NAME = ModchartFile.MOD_NAME; // the modifier name
	public static inline final MOD_CLASS = ModchartFile.MOD_CLASS; // the class/custom mod it uses
	public static inline final MOD_TYPE = ModchartFile.MOD_TYPE; // the type, which changes if its for the player, opponent, a specific lane or all
	public static inline final MOD_PF = ModchartFile.MOD_PF; // the playfield that mod uses
	public static inline final MOD_LANE = ModchartFile.MOD_LANE; // the lane the mod uses

	public static inline final EVENT_TYPE = ModchartFile.EVENT_TYPE; // event type (set or ease)
	public static inline final EVENT_DATA = ModchartFile.EVENT_DATA; // event data
	public static inline final EVENT_REPEAT = ModchartFile.EVENT_REPEAT; // event repeat data

	public static inline final EVENT_TIME = ModchartFile.EVENT_TIME; // event time (in beats)
	public static inline final EVENT_SETDATA = ModchartFile.EVENT_SETDATA; // event data (for sets)
	public static inline final EVENT_EASETIME = ModchartFile.EVENT_EASETIME; // event ease time
	public static inline final EVENT_EASE = ModchartFile.EVENT_EASE; // event ease
	public static inline final EVENT_EASEDATA = ModchartFile.EVENT_EASEDATA; // event data (for eases)

	public static inline final EVENT_REPEATBOOL = ModchartFile.EVENT_REPEATBOOL; // if event should repeat
	public static inline final EVENT_REPEATCOUNT = ModchartFile.EVENT_REPEATCOUNT; // how many times it repeats
	public static inline final EVENT_REPEATBEATGAP = ModchartFile.EVENT_REPEATBEATGAP; // how many beats in between each repeat

	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camGamePreview:FlxCamera;
	public var camNotes:FlxCamera;
	public var notes:FlxTypedGroup<Note>;

	public var strumLine:FlxSprite;

	public var strumLineNotes:FlxTypedGroup<StrumNoteType>;
	public var opponentStrums:FlxTypedGroup<StrumNoteType>;
	public var playerStrums:FlxTypedGroup<StrumNoteType>;
	public var unspawnNotes:Array<Note> = [];
	public var loadedNotes:Array<Note> = []; // stored notes from the chart that unspawnNotes can copy from
	public var unspawnIndex:Int = 0;
	public var vocals:SoundGroup;
	#if (PSYCH && PSYCHVERSION >= "0.7.3")
	public var opponentVocals:FlxSound;
	#end

	public var generatedMusic:Bool = false;

	public var grid:FlxBackdrop;
	public var line:FlxSprite;

	public var beatTexts:Array<FlxText> = [];

	public var repeatEventSprites:FlxTypedGroup<ModchartEditorEvent>;
	public var eventSprites:FlxTypedGroup<ModchartEditorEvent>;
	var repeatEventColorEntries:Array<{data:Array<Dynamic>, color:Int}> = [];
	static final REPEAT_COLOR_PALETTE:Array<Int> = [
		0xFFFFE600, // Yellow (1st repeat event)
		0xFF00E5FF, // Cyan
		0xFFFF44CC, // Magenta
		0xFF66FF66, // Lime
		0xFFFF9922, // Orange
		0xFFBB77FF, // Violet
		0xFFFF5566, // Coral
		0xFF00FFAA  // Mint
	];

	public static var gridSize:Int = 64;

	public var highlight:FlxSprite;
	public var debugText:FlxText;

	public var highlightedEvent:Array<Dynamic> = null;
	public var stackedHighlightedEvents:Array<Array<Dynamic>> = [];

	public var UI_box:FlxUITabMenu;

	public var textBlockers:Array<FlxInputText> = [];

	public var maniaChanges:Array<{time:Float, playerKeys:Int, opponentKeys:Int}> = [];
	public var initialPlayerKeyCount:Int = 4;
	public var initialOpponentKeyCount:Int = 4;
	public var currentEditorPlayerKeyCount:Int = 4;
	public var currentEditorOpponentKeyCount:Int = 4;
	public var lanePathGroup:flixel.group.FlxGroup;

	var scrollBlockers:Array<FlxUIDropDownMenu> = [];

	public var playbackSpeed:Float = 1;

	public var activeModifiersText:FlxText;
	public var selectedEventBox:FlxSprite;

	public var inst:FlxSound;

	#if (PSYCH && PSYCHVERSION >= "0.7.1")
	var backupGpu:Bool;
	#end

	public var tweenPreview:TweenGraph = new TweenGraph();

	public var check_diff_modchart:FlxUICheckBox;
	public var check_autoSave:FlxUICheckBox;
	var autoSaveTimer:FlxTimer;

	#if LEATHER
	public var check_previewStage:FlxUICheckBox;
	var camStagePreview:FlxCamera;
	var previewStageGroup:StageGroup;
	var previewCharP1:Character;
	var previewCharP2:Character;
	var previewCharGF:Character;
	var editorBG:FlxSprite;
	var previewSung:Map<String, Bool> = new Map(); // latch: noteData:strumTime already sang
	var songEndedFlag:Bool = false;
	#end

	override public function new() {
		super();
	}

	public static function clearCaches():Void {
		#if LEATHER
		ColorSwap.colorSwapCache.clear();
		Note.clearFallbackCaches();
		Note.framesCache.clear();
		StrumNote.clearCache();
		#end
	}

	override public function create() {
		#if (PSYCH && PSYCHVERSION >= "0.7.1")
		backupGpu = ClientPrefs.data.cacheOnGPU;
		ClientPrefs.data.cacheOnGPU = false;
		#end
		clearCaches();
		#if PSYCH
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();
		#end
		#if (PSYCH && PSYCHVERSION >= "0.7.3")
		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
		#else
		camGame = new FlxCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;

		FlxG.cameras.reset(camGame);
		FlxG.cameras.add(camHUD, false);

		FlxG.cameras.setDefaultDrawTarget(camGame, true);
		#end

		camGamePreview = new FlxCamera();
		camGamePreview.bgColor.alpha = 0;

		camNotes = new FlxCamera();
		camNotes.bgColor.alpha = 0;
		FlxG.cameras.add(camNotes, false);

		#if LEATHER
		FlxG.cameras.add(camGamePreview, false);
		if (camStagePreview == null) {
			camStagePreview = new FlxCamera();
			camStagePreview.bgColor = 0xFF181818;
			camStagePreview.visible = false;
			FlxG.cameras.insert(camStagePreview, 0, false);
			FlxG.camera = camGame;
			if (FlxG.game != null && camStagePreview.flashSprite != null && camGame.flashSprite != null) {
				var gameIdx:Int = FlxG.game.getChildIndex(camGame.flashSprite);
				FlxG.game.addChildAt(camStagePreview.flashSprite, gameIdx > 0 ? (gameIdx - 1) : 0);
			}
		}
		#else
		FlxG.cameras.add(camGamePreview, false);
		#end

		persistentUpdate = true;
		persistentDraw = true;

		var bg:FlxSprite = new FlxSprite(0, 0).makeBackground(FlxColor.WHITE);
		bg.screenCenter();
		add(bg);
		#if LEATHER
		editorBG = bg;
		#end

		#if PSYCH
		if (PlayState.isPixelStage) // Skew Kills Pixel Notes (How are you going to stretch already pixelated bit by bit notes?)
		{
			modifierList.remove(SkewModifier);
			modifierList.remove(SkewXModifier);
			modifierList.remove(SkewYModifier);
		}
		#end

		if (PlayState.SONG == null)
			PlayState.SONG = game.SongLoader.loadFromJson('normal', 'tutorial');

		Conductor.mapBPMChanges(PlayState.SONG);
		#if (PSYCH && PSYCHVERSION >= "0.7")
		Conductor.bpm = PlayState.SONG.bpm;
		#else
		Conductor.changeBPM(PlayState.SONG.bpm);
		#end

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		FlxG.mouse.visible = true;

		#if LEATHER
		var SONG = PlayState.SONG;
		initialPlayerKeyCount = SONG != null && SONG.playerKeyCount != null && SONG.playerKeyCount > 0 ? SONG.playerKeyCount : 4;
		initialOpponentKeyCount = SONG != null && SONG.keyCount != null && SONG.keyCount > 0 ? SONG.keyCount : 4;
		currentEditorPlayerKeyCount = initialPlayerKeyCount;
		currentEditorOpponentKeyCount = initialOpponentKeyCount;

		maniaChanges = [];
		var chartEvents:Array<Dynamic> = [];
		if (SONG != null && SONG.events != null) {
			for (e in SONG.events) chartEvents.push(e);
		}
		var songEventsPath:String = Paths.songEvents(SONG.song.toLowerCase(), PlayState.storyDifficultyStr.toLowerCase());
		if (Assets.exists(songEventsPath)) {
			try {
				var parsed = SongLoader.parseLegacy(Json.parse(Assets.getText(songEventsPath)), SONG.song).events;
				for (e in parsed) chartEvents.push(e);
			} catch (err:Dynamic) {}
		}
		for (event in chartEvents) {
			if (event != null && event.length >= 3) {
				var evName = Std.string(event[0]).toLowerCase();
				if (evName == "change keycount" || evName == "change mania" || evName == "change keys") {
					var time:Float = Std.parseFloat(Std.string(event[1]));
					var pkStr:String = StringTools.trim(Std.string(event[2]));
					var kStr:String = (event.length > 3) ? StringTools.trim(Std.string(event[3])) : "";
					var pKeys:Null<Int> = Std.parseInt(pkStr);
					var oKeys:Null<Int> = Std.parseInt(kStr);
					if (pKeys == null || pKeys < 1) pKeys = (oKeys != null && oKeys >= 1) ? oKeys : initialPlayerKeyCount;
					if (oKeys == null || oKeys < 1) oKeys = pKeys;
					maniaChanges.push({time: time, playerKeys: pKeys, opponentKeys: oKeys});
				}
			}
		}
		maniaChanges.sort((a, b) -> Std.int(a.time - b.time));
		MusicBeatState.windowNameSuffix = " - " + (SONG?.song ?? "Unknown Song") + " (Modchart Editor)";
		if (Std.string(SONG.ui_Skin) == "null")
			SONG.ui_Skin = SONG.stage == "school" || SONG.stage == "school-mad" || SONG.stage == "evil-school" ? "pixel" : "default";

		// yo poggars
		if (SONG.ui_Skin == "default")
			SONG.ui_Skin = Options.getData("uiSkin");

		ui_settings = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/config"));
		mania_size = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/maniasize"));
		mania_offset = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/maniaoffset"));

		if (Assets.exists(Paths.txt("ui skins/" + SONG.ui_Skin + "/maniagap")))
			mania_gap = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/maniagap"));
		else
			mania_gap = CoolUtil.coolTextFile(Paths.txt("ui skins/default/maniagap"));

		types = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/types"));

		arrow_Configs.set("default", CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/default")));
		type_Configs.set("default", CoolUtil.coolTextFile(Paths.txt("arrow types/default")));

		arrow_Type_Sprites.set("default", Paths.getSparrowAtlas('ui skins/' + SONG.ui_Skin + "/arrows/default", 'shared', true));

		// Notes get their frames through Note.getFrames(), which gates the chosen
		// skin behind PlayState.instance and its `types` list. PlayState is destroyed
		// (instance = null) when the editor is opened from gameplay, and there is no
		// instance when it is opened from the toolbox, so every note used to fall
		// back to the default skin while the strums (which read SONG.ui_Skin directly)
		// stayed correct. The engine's own ChartingState sets up an instance the same
		// way so its notes keep the selected skin.
		if (PlayState.instance == null) {
			PlayState.instance = new PlayState();
			PlayState.instance.setupUISkinConfigs(SONG.ui_Skin);
		}
		#end

		#if (PSYCH)
		strumLine = new FlxSprite(#if !(PSYCHVERSION >= "0.7") ClientPrefs.middleScroll #else ClientPrefs.data.middleScroll #end
			?PlayState.STRUM_X_MIDDLESCROLL:PlayState.STRUM_X, 50).makeGraphic(FlxG.width, 10);
		if (ModchartUtil.getDownscroll(this))
			strumLine.y = FlxG.height - 150;
		#else
		strumLine = new FlxSprite(0, 100).makeGraphic(FlxG.width, 10);
		#if LEATHER
		if (ModchartUtil.getDownscroll(this))
			strumLine.y = FlxG.height - 100;
		#end
		#end

		strumLine.scrollFactor.set();

		strumLineNotes = new FlxTypedGroup<StrumNoteType>();
		add(strumLineNotes);

		opponentStrums = new FlxTypedGroup<StrumNoteType>();
		playerStrums = new FlxTypedGroup<StrumNoteType>();

		generateSong(PlayState.SONG);

		playfieldRenderer = new PlayfieldRenderer(strumLineNotes, notes, this);
		playfieldRenderer.cameras = [camNotes];
		playfieldRenderer.inEditor = true;
		playfieldRenderer.editorPaused = true;
		
		lanePathGroup = new flixel.group.FlxGroup();
		add(lanePathGroup);
		regenerateLanePaths();
		add(playfieldRenderer);

		// strumLineNotes.cameras = [camHUD];
		// notes.cameras = [camHUD];

		#if ("flixel-addons" >= "3.0.0")
		grid = new FlxBackdrop(FlxGraphic.fromBitmapData(createGrid(gridSize, gridSize, FlxG.width, gridSize)), FlxAxes.X, 0, 0);
		#else
		grid = new FlxBackdrop(FlxGraphic.fromBitmapData(createGrid(gridSize, gridSize, FlxG.width, gridSize)), 0, 0, true, false);
		#end

		// #if ("flixel-addons" >= "3.0.0")
		// grid = new FlxBackdrop(FlxGraphic.fromBitmapData(createGrid(gridSize, gridSize, Std.int(gridSize*48), gridSize)), FlxAxes.X, 0, 0);
		// #else
		// grid = new FlxBackdrop(FlxGraphic.fromBitmapData(createGrid(gridSize, gridSize, Std.int(gridSize*48), gridSize)), 0, 0, true, false);
		// #end

		add(grid);

		for (i in 0...12) {
			var beatText = new FlxText(-50, gridSize, 0, i + "", 32);
			beatText.color = FlxColor.BLACK;
			add(beatText);
			beatTexts.push(beatText);
		}

		repeatEventSprites = new FlxTypedGroup<ModchartEditorEvent>();
		add(repeatEventSprites);

		eventSprites = new FlxTypedGroup<ModchartEditorEvent>();
		add(eventSprites);

		highlight = new FlxSprite().makeGraphic(gridSize, gridSize);
		highlight.alpha = 0.5;
		add(highlight);

		selectedEventBox = new FlxSprite().makeGraphic(32, 32);
		selectedEventBox.y = gridSize * 0.5;
		selectedEventBox.visible = false;
		add(selectedEventBox);

		updateEventSprites();

		line = new FlxSprite().makeGraphic(10, gridSize);
		line.color = FlxColor.BLACK;
		add(line);

		if (Options.getData("middlescroll")) {
			generateStaticArrows(50, false);
			generateStaticArrows(0.5, true);
		} else {
			generateStaticArrows(0, false);
			generateStaticArrows(1, true);
		}
		NoteMovement.getDefaultStrumPosEditor(this);
		if (playfieldRenderer != null) {
			playfieldRenderer.modifierTable.reconstructTable();
			regenerateLanePaths();
		}

		// gridGap = FlxMath.remapToRange(Conductor.stepCrochet, 0, Conductor.stepCrochet, 0, gridSize); //idk why i even thought this was how i do it
		// trace(gridGap);

		debugText = new FlxText(0, gridSize * 2, 0, "", 16);
		debugText.alignment = FlxTextAlign.LEFT;
		debugText.color = FlxColor.BLACK;
		debugText.antialiasing = false;

		var tabs = [
			{name: "Editor", label: 'Editor'},
			{name: "Modifiers", label: 'Modifiers'},
			{name: "Events", label: 'Events'},
			{name: "Playfields", label: 'Playfields'},
		];

		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.resize(FlxG.width - 200, 550);
		UI_box.x = 100;
		UI_box.y = gridSize * 2;
		UI_box.scrollFactor.set();
		add(UI_box);

		add(debugText);

		super.create(); // do here because tooltips be dumb
		_ui.load(null);
		setupEditorUI();
		setupModifierUI();
		setupEventUI();
		setupPlayfieldUI();

		autoSaveTimer = new FlxTimer().start(300, function(tmr) {
			if (check_autoSave.checked) {
				saveModchartJson(this);
				showAutoSaveNotification();
			}
		}, 0);

		var hideNotes:FlxButton = new FlxButton(0, FlxG.height, 'Show/Hide Notes', function() {
			// camHUD.visible = !camHUD.visible;
			playfieldRenderer.visible = !playfieldRenderer.visible;
		});
		hideNotes.scale.y *= 1.5;
		hideNotes.updateHitbox();
		hideNotes.y -= hideNotes.height;
		add(hideNotes);

		var hidenHud:Bool = false;
		var hideUI:FlxButton = new FlxButton(FlxG.width, FlxG.height, 'Show/Hide UI', function() {
			hidenHud = !hidenHud;
			songSlider.alpha = sliderRate.alpha = UI_box.alpha = debugText.alpha = hidenHud ? 0 : 1;
			// camGame.visible = !camGame.visible;
		});
		hideUI.y -= hideUI.height;
		hideUI.x -= hideUI.width;
		add(hideUI);

		var helpBtn:FlxButton = new FlxButton(0, hideUI.y, 'Help', function() {
			openSubState(new ModchartEditorHelpSubstate());
		});
		helpBtn.x = hideUI.x - helpBtn.width - 5;
		add(helpBtn);

		playfieldRenderer.editorPaused = true;
		setPosition(0);
		dirtyUpdateNotes = true;
		dirtyUpdateEvents = true;
	}

	#if (PSYCH && PSYCHVERSION >= "0.7.1")
	override public function destroy() {
		ClientPrefs.data.cacheOnGPU = backupGpu;
		if (autoSaveTimer != null) autoSaveTimer.cancel();
		clearCaches();
		#if LEATHER
		if (camStagePreview != null) {
			if (FlxG.cameras.list != null && FlxG.cameras.list.contains(camStagePreview))
				FlxG.cameras.remove(camStagePreview);
			camStagePreview = null;
		}
		destroyStagePreview();
		if (PlayState.SONG != null) {
			PlayState.SONG.keyCount = initialOpponentKeyCount;
			PlayState.SONG.playerKeyCount = initialPlayerKeyCount;
		}
		#end
		super.destroy();
	}
	#else
	override public function destroy() {
		if (autoSaveTimer != null) autoSaveTimer.cancel();
		clearCaches();
		#if LEATHER
		if (camStagePreview != null) {
			if (FlxG.cameras.list != null && FlxG.cameras.list.contains(camStagePreview))
				FlxG.cameras.remove(camStagePreview);
			camStagePreview = null;
		}
		destroyStagePreview();
		if (PlayState.SONG != null) {
			PlayState.SONG.keyCount = initialOpponentKeyCount;
			PlayState.SONG.playerKeyCount = initialPlayerKeyCount;
		}
		#end
		super.destroy();
	}
	#end

	static inline final PRE_ROLL_BEATS:Float = 5;

	var preRolling:Bool = false;
	var editorPosition:Float = 0;

	function setPosition(value:Float):Void {
		editorPosition = value;
		Conductor.songPosition = value;
		#if LEATHER
		updateKeyCountForTime(value);
		previewSung.clear();
		#end
		var audioTime:Float = value < 0 ? 0 : value;
		inst.time = audioTime;
		if (vocals != null) {
			vocals.time = audioTime;
		}
		#if (PSYCH && PSYCHVERSION >= "0.7.3")
		if (opponentVocals != null) {
			opponentVocals.time = audioTime;
		}
		#end
		if (songSlider != null) {
			songSlider.value = value;
		}
	}

	var dirtyUpdateNotes:Bool = false;
	var dirtyUpdateEvents:Bool = false;
	var dirtyUpdateModifiers:Bool = false;
	var totalElapsed:Float = 0;

	override public function update(elapsed:Float) {
		#if LEATHER
		FlxG.camera = camGame;
		#end
		if (songEndedFlag) {
			songEndedFlag = false;
			// the inst channel is already torn down by flixel at this point, so
			// pausing/seeking is a safe no-op on it; vocals may still hold a live
			// channel and must be stopped before we rewind.
			try { inst.pause(); } catch (_:Dynamic) {}
			if (vocals != null) try { vocals.stop(); } catch (_:Dynamic) {}
			#if (PSYCH && PSYCHVERSION >= "0.7.3")
			if (opponentVocals != null) try { opponentVocals.stop(); } catch (_:Dynamic) {}
			#end
			playfieldRenderer.editorPaused = true;
			try { setPosition(0); } catch (_:Dynamic) {}
			dirtyUpdateNotes = true;
			dirtyUpdateEvents = true;
		}
		totalElapsed += elapsed;
		highlight.alpha = 0.8 + Math.sin(totalElapsed * 5) * 0.15;
		super.update(elapsed);
		var minTime:Float = -Conductor.crochet * PRE_ROLL_BEATS;
		if (editorPosition < minTime) {
			inst.pause();
			preRolling = false;
			setPosition(minTime);
			playfieldRenderer.editorPaused = true;
			dirtyUpdateNotes = true;
			dirtyUpdateEvents = true;
		} else if (inst.length > 0 && editorPosition >= inst.length) {
			inst.pause();
			preRolling = false;
			playfieldRenderer.editorPaused = true;
			if (vocals != null) {
				vocals.pause();
			}
			#if (PSYCH && PSYCHVERSION >= "0.7.3")
			if (opponentVocals != null) {
				opponentVocals.pause();
			}
			#end
			setPosition(0);
			dirtyUpdateNotes = true;
			dirtyUpdateEvents = true;
		}
		if (preRolling && editorPosition >= 0) {
			preRolling = false;
			playfieldRenderer.editorPaused = false;
			setPosition(editorPosition);
			inst.play();
			if (vocals != null)
				vocals.play();
			#if (PSYCH && PSYCHVERSION >= "0.7.3")
			if (opponentVocals != null)
				opponentVocals.play();
			#end
			dirtyUpdateNotes = true;
			dirtyUpdateEvents = true;
		}
		if (inst.playing || (preRolling && !playfieldRenderer.editorPaused) || (!playfieldRenderer.editorPaused && editorPosition >= 0)) {
			editorPosition += FlxG.elapsed * 1000.0 * inst.pitch;
			Conductor.songPosition = editorPosition;
			#if LEATHER
			updateKeyCountForTime(editorPosition);
			#end
			if (songSlider != null)
				songSlider.value = editorPosition;
		}

		// curDecStep walks the BPM change map so it stays monotonic across
		// tempo changes; songPosition / stepCrochet would jump backwards when
		// the live stepCrochet grows at a slower section.
		var songPosPixelPos = ((curDecStep % 4) * gridSize);
		grid.x = -curDecStep * gridSize;
		line.x = gridSize * 4;

		for (i in 0...beatTexts.length) {
			beatTexts[i].x = -songPosPixelPos + (gridSize * 4 * (i + 1)) - 16;
			var beatStr = Std.string(curBeat + i);
			if (beatTexts[i].text != beatStr)
				beatTexts[i].text = beatStr;
		}
		var eventIsSelected:Bool = false;
		for (spr in eventSprites.members) {
			if (!spr.alive)
				continue;
			var pos = grid.x + (spr.getBeatTime() * gridSize * 4) + (gridSize * 4);
			spr.x = pos;
			if (highlightedEvent != null && spr.data == highlightedEvent) {
				eventIsSelected = true;
				selectedEventBox.x = pos;
			}
		}
		for (ghost in repeatEventSprites.members) {
			if (ghost.alive)
				ghost.x = grid.x + (ghost.getBeatTime() * gridSize * 4) + (gridSize * 4);
		}
		selectedEventBox.visible = eventIsSelected;

		var blockInput = false;
		for (i in textBlockers)
			if (i.hasFocus) {
				blockInput = true;
				#if (PSYCH && PSYCHVERSION >= "0.7")
				ClientPrefs.toggleVolumeKeys(false);
				#elseif (PSYCH && !(PSYCHVERSION >= "0.7"))
				FlxG.sound.muteKeys = [];
				FlxG.sound.volumeDownKeys = [];
				FlxG.sound.volumeUpKeys = [];
				#end
			}

		for (i in scrollBlockers)
			if (i.dropPanel.visible)
				blockInput = true;

		if (!blockInput) {
			#if (PSYCH && PSYCHVERSION >= "0.7")
			ClientPrefs.toggleVolumeKeys(true);
			#elseif (PSYCH && !(PSYCHVERSION >= "0.7"))
			FlxG.sound.muteKeys = TitleState.muteKeys;
			FlxG.sound.volumeDownKeys = TitleState.volumeDownKeys;
			FlxG.sound.volumeUpKeys = TitleState.volumeUpKeys;
			#end
			if (FlxG.keys.justPressed.SPACE) {
				if (inst.playing || (preRolling && !playfieldRenderer.editorPaused)) {
					inst.pause();
					preRolling = false;
					if (vocals != null)
						vocals.pause();
					#if (PSYCH && PSYCHVERSION >= "0.7.3")
					if (opponentVocals != null)
						opponentVocals.pause();
					#end
					playfieldRenderer.editorPaused = true;
				} else if (editorPosition < 0) {
					preRolling = true;
					playfieldRenderer.editorPaused = false;
					dirtyUpdateNotes = true;
					dirtyUpdateEvents = true;
				} else {
					if (vocals != null) {
						vocals.play();
						vocals.pause();
						vocals.time = editorPosition;
						vocals.play();
					}
					#if (PSYCH && PSYCHVERSION >= "0.7.3")
					if (opponentVocals != null) {
						opponentVocals.play();
						opponentVocals.pause();
						opponentVocals.time = editorPosition;
						opponentVocals.play();
					}
					#end
					setPosition(editorPosition);
					inst.play();
					playfieldRenderer.editorPaused = false;
					dirtyUpdateNotes = true;
					dirtyUpdateEvents = true;
				}
			}
			var shiftThing:Int = 1;
			if (FlxG.keys.pressed.SHIFT)
				shiftThing = 4;
			if (FlxG.mouse.wheel != 0) {
				inst.pause();
				if (vocals != null)
					vocals.pause();
				#if (PSYCH && PSYCHVERSION >= "0.7.3")
				if (opponentVocals != null)
					opponentVocals.pause();
				#end
				setPosition(editorPosition + (FlxG.mouse.wheel * Conductor.stepCrochet * 0.8 * shiftThing));
				playfieldRenderer.editorPaused = true;
				dirtyUpdateNotes = true;
				dirtyUpdateEvents = true;
			}

			if (FlxG.keys.justPressed.D || FlxG.keys.justPressed.RIGHT) {
				inst.pause();
				if (vocals != null)
					vocals.pause();
				#if (PSYCH && PSYCHVERSION >= "0.7.3")
				if (opponentVocals != null)
					opponentVocals.pause();
				#end
				playfieldRenderer.editorPaused = true;
				setPosition(editorPosition + (Conductor.crochet * 4 * shiftThing));

				dirtyUpdateNotes = true;
				dirtyUpdateEvents = true;
			}
			if (FlxG.keys.justPressed.A || FlxG.keys.justPressed.LEFT) {
				inst.pause();
				if (vocals != null)
					vocals.pause();
				#if (PSYCH && PSYCHVERSION >= "0.7.3")
				if (opponentVocals != null)
					opponentVocals.pause();
				#end
				playfieldRenderer.editorPaused = true;
				setPosition(editorPosition - (Conductor.crochet * 4 * shiftThing));

				dirtyUpdateNotes = true;
				dirtyUpdateEvents = true;
			}
			var holdingShift = FlxG.keys.pressed.SHIFT;
			var holdingLB = FlxG.keys.pressed.LBRACKET;
			var holdingRB = FlxG.keys.pressed.RBRACKET;
			var pressedLB = FlxG.keys.justPressed.LBRACKET;
			var pressedRB = FlxG.keys.justPressed.RBRACKET;

			var curSpeed = playbackSpeed;

			if (!holdingShift && pressedLB || holdingShift && holdingLB)
				playbackSpeed -= 0.01;
			if (!holdingShift && pressedRB || holdingShift && holdingRB)
				playbackSpeed += 0.01;
			if (FlxG.keys.pressed.ALT && (pressedLB || pressedRB || holdingLB || holdingRB))
				playbackSpeed = 1;
			//
			if (curSpeed != playbackSpeed)
				dirtyUpdateEvents = true;
		}

		if (playbackSpeed <= 0.5)
			playbackSpeed = 0.5;
		if (playbackSpeed >= 3)
			playbackSpeed = 3;

		playfieldRenderer.speed = playbackSpeed; // adjust the speed of tweens
		#if FLX_PITCH
		inst.pitch = playbackSpeed;
		vocals.pitch = playbackSpeed;
		#if (PSYCH && PSYCHVERSION >= "0.7.3")
		if (opponentVocals != null)
			opponentVocals.pitch = playbackSpeed;
		#end
		#end

		if (dirtyUpdateNotes) {
			var n = notes.length - 1;
			while (n >= 0) {
				var daNote = notes.members[n];
				if (daNote != null) {
					daNote.wasGoodHit = false;
					daNote.active = false;
					daNote.visible = false;
					notes.remove(daNote, true);
				}
				--n;
			}
			// O(log N) binary search in loadedNotes to avoid end-of-song freezes
			var lo:Int = 0;
			var hi:Int = loadedNotes.length;
			var minTime:Float = Conductor.songPosition - 350;
			while (lo < hi) {
				var mid:Int = (lo + hi) >> 1;
				if (loadedNotes[mid].strumTime < minTime)
					lo = mid + 1;
				else
					hi = mid;
			}
			unspawnIndex = lo;
			dirtyUpdateNotes = false;
			#if LEATHER
			previewSung.clear();
			#end
		}

		if (unspawnIndex < loadedNotes.length) {
			var time:Float = 2000;
			if (PlayState.SONG.speed < 1)
				time /= PlayState.SONG.speed;

			while (unspawnIndex < loadedNotes.length) {
				var dunceNote:Note = loadedNotes[unspawnIndex];
				if (dunceNote.strumTime - Conductor.songPosition >= time)
					break;
				unspawnIndex++;
				dunceNote.active = true;
				dunceNote.visible = true;
				dunceNote.wasGoodHit = false;
				notes.insert(0, dunceNote);
				#if PSYCH
				dunceNote.spawned = true;
				#end
			}
		}

		var noteKillOffset = 350 / PlayState.SONG.speed;

		#if LEATHER
		// sing pass MUST run before the kill loop below, else head notes are
		// removed the very frame they cross their strumTime and never animate.
		if (check_previewStage != null && check_previewStage.checked)
			updateStagePreviewSing();
		#end

		var nIdx:Int = 0;
		while (nIdx < notes.members.length) {
			var daNote:Note = notes.members[nIdx];
			if (!daNote.alive || !daNote.exists) {
				nIdx++;
				continue;
			}
			var removed:Bool = false;
			var canAutoHit:Bool = #if LEATHER daNote.shouldHit #else !daNote.ignoreNote #end;
			if (canAutoHit && Conductor.songPosition >= daNote.strumTime) {
				daNote.wasGoodHit = true;
				#if PSYCH
				#if (PSYCHVERSION >= "0.7")
				var spr:StrumNoteType = null;
				if (!daNote.mustPress) {
					if (opponentStrums != null && daNote.noteData >= 0 && daNote.noteData < opponentStrums.members.length)
						spr = opponentStrums.members[daNote.noteData];
				} else {
					if (playerStrums != null && daNote.noteData >= 0 && daNote.noteData < playerStrums.members.length)
						spr = playerStrums.members[daNote.noteData];
				}
				if (spr != null) {
					spr.playAnim("confirm", true);
					spr.resetAnim = Conductor.stepCrochet * 1.25 / 1000 / playbackSpeed;
				}
				#else
				var strum:StrumNoteType = null;
				var targetGroup = daNote.mustPress ? playerStrums : opponentStrums;
				if (targetGroup != null && daNote.noteData >= 0 && daNote.noteData < targetGroup.members.length)
					strum = targetGroup.members[daNote.noteData];
				else if (strumLineNotes != null) {
					var idx = daNote.noteData + (daNote.mustPress ? NoteMovement.keyCount : 0);
					if (idx >= 0 && idx < strumLineNotes.members.length)
						strum = strumLineNotes.members[idx];
				}
				if (strum != null) {
					strum.playAnim("confirm", true);
					strum.resetAnim = 0.15;
					if (daNote.isSustainNote && !daNote.animation.curAnim.name.endsWith('end')) {
						strum.resetAnim = 0.3;
					}
				}
				#end
				#else
				var strum:StrumNoteType = null;
				var targetGroup = daNote.mustPress ? playerStrums : opponentStrums;
				if (targetGroup != null && daNote.noteData >= 0 && daNote.noteData < targetGroup.members.length)
					strum = targetGroup.members[daNote.noteData];
				else if (strumLineNotes != null) {
					var idx = daNote.noteData + (daNote.mustPress ? NoteMovement.keyCount : 0);
					if (idx >= 0 && idx < strumLineNotes.members.length)
						strum = strumLineNotes.members[idx];
				}
				if (strum != null) {
					strum.playAnim("confirm", true);
					strum.resetAnim = 0.15;
					if (daNote.isSustainNote && !daNote.animation.curAnim.name.endsWith('end')) {
						strum.resetAnim = 0.3;
					}
				}
				#end
				if (!daNote.isSustainNote) {
					notes.remove(daNote, true);
					removed = true;
				}
			}

			if (!removed && Conductor.songPosition > noteKillOffset + daNote.strumTime) {
				daNote.active = false;
				daNote.visible = false;

				notes.remove(daNote, true);
				removed = true;
			}
			if (!removed)
				nIdx++;
		}

		if (FlxG.mouse.y < grid.y + grid.height && FlxG.mouse.y > grid.y) // not using overlap because the grid would go out of world bounds
		{
			if (FlxG.keys.pressed.SHIFT)
				highlight.x = FlxG.mouse.x;
			else
				highlight.x = (Math.floor((FlxG.mouse.x - (grid.x % gridSize)) / gridSize) * gridSize) + (grid.x % gridSize);

			var mouseOnEvent = false;
			eventSprites.forEachAlive(function(event:ModchartEditorEvent) {
				if (FlxG.mouse.overlaps(event))
					mouseOnEvent = true;
			});

			if (mouseOnEvent) {
				if (FlxG.mouse.justPressed) {
					stackedHighlightedEvents = []; // reset stacked events
					eventSprites.forEachAlive(function(event:ModchartEditorEvent) {
						if (FlxG.mouse.overlaps(event)) {
							highlightedEvent = event.data;
							stackedHighlightedEvents.push(event.data);
						}
					});
					onSelectEvent();
					updateStackedEventDataStepper();
				} else if (FlxG.keys.justPressed.BACKSPACE && highlightedEvent != null) {
					deleteEvent();
				}
			} else if (FlxG.mouse.justPressed) {
				var timeFromMouse = ((highlight.x - grid.x) / gridSize / 4) - 1;
				var event = addNewEvent(timeFromMouse);
				highlightedEvent = event;
				onSelectEvent();
				updateEventSprites();
				dirtyUpdateEvents = true;
			}
		}

		if (dirtyUpdateModifiers) {
			playfieldRenderer.tweenManager.clear();
			playfieldRenderer.eventManager.clearEvents();
			playfieldRenderer.modifierTable.clear();
			playfieldRenderer.modchart.loadModifiers();
			playfieldRenderer.modifierTable.reconstructTable();
			dirtyUpdateEvents = true;
			dirtyUpdateModifiers = false;
		}
		if (dirtyUpdateEvents) {
			playfieldRenderer.tweenManager.clear();
			playfieldRenderer.eventManager.clearEvents();
			playfieldRenderer.modifierTable.resetMods();
			playfieldRenderer.modchart.loadEvents();
			dirtyUpdateEvents = false;
			playfieldRenderer.update(0);
			updateEventSprites();
		}

		#if LEATHER
		if (check_previewStage != null && check_previewStage.checked) {
			danceCharPreview(previewCharP1, elapsed);
			danceCharPreview(previewCharP2, elapsed);
			danceCharPreview(previewCharGF, elapsed);
		}
		#end

		if (playfieldRenderer.modchart.data.playfields != playfieldCountStepper.value) {
			playfieldRenderer.modchart.data.playfields = Std.int(playfieldCountStepper.value);
			playfieldRenderer.modchart.loadPlayfields();
			regenerateLanePaths();
		}

		if (FlxG.keys.justPressed.ESCAPE) {
			var exitFunc = function() {
				#if (PSYCH && PSYCHVERSION >= "0.7")
				ClientPrefs.toggleVolumeKeys(true);
				#elseif (PSYCH && !(PSYCHVERSION >= "0.7"))
				FlxG.sound.muteKeys = TitleState.muteKeys;
				FlxG.sound.volumeDownKeys = TitleState.volumeDownKeys;
				FlxG.sound.volumeUpKeys = TitleState.volumeUpKeys;
				#end
				FlxG.mouse.visible = false;
				inst.stop();
				if (vocals != null)
					vocals.stop();
				#if (PSYCH && PSYCHVERSION >= "0.7.3")
				if (opponentVocals != null)
					opponentVocals.stop();
				#end

				#if (PSYCH && PSYCHVERSION >= "0.7")
				backend.StageData.loadDirectory(PlayState.SONG);
				#elseif (PSYCH && !(PSYCHVERSION >= "0.7"))
				StageData.loadDirectory(PlayState.SONG);
				#end
				#if LEATHER
				if (PlayState.SONG != null) {
					PlayState.SONG.keyCount = initialOpponentKeyCount;
					PlayState.SONG.playerKeyCount = initialPlayerKeyCount;
				}
				#end
				PlayState.modchartingMode = false;
				PlayState.chartingMode = false;
				LoadingState.loadAndSwitchState(() -> new PlayState());
			};
			if (hasUnsavedChanges) {
				persistentUpdate = false;
				openSubState(new ModchartEditorExitSubstate(exitFunc));
			} else
				exitFunc();
		}

		var curBpmChange = getBPMFromSeconds(Conductor.songPosition);
		if (curBpmChange.songTime <= 0) {
			curBpmChange.bpm = PlayState.SONG.bpm; // start bpm
		}
		if (curBpmChange.bpm != Conductor.bpm) {
			// trace('changed bpm to ' + curBpmChange.bpm);
			#if (PSYCH && PSYCHVERSION >= "0.7")
			Conductor.bpm = curBpmChange.bpm;
			#else
			Conductor.changeBPM(curBpmChange.bpm);
			#end
		}

		debugText.text = Std.string(FlxMath.roundDecimal(Conductor.songPosition / 1000, 2))
			+ " / "
			+ Std.string(FlxMath.roundDecimal(inst.length / 1000, 2))
			+ "\nBPM: "
			+ FlxMath.roundDecimal(Conductor.bpm, 2)
			+ "\nBeat: "
			+ curBeat
			+ "\nStep: "
			+ curStep
			+ "\nDec Beat:\n"
			+ FlxMath.roundDecimal(curDecBeat, 2)
			+ "\nDec Step:\n"
			+ FlxMath.roundDecimal(curDecStep, 2)
			+ "\n";

		var leText = new StringBuf();
		leText.add("Active Modifiers: \n");
		for (mod in playfieldRenderer.modifierTable.modsArray) {
			if (mod.currentValue != mod.baseValue || mod.hasActiveSubValues()) {
				leText.add(mod.tag);
				leText.add(": ");
				leText.add(FlxMath.roundDecimal(mod.currentValue, 2));
				for (subModName => subMod in mod.subValues) {
					leText.add("    ");
					leText.add(subModName);
					leText.add(": ");
					leText.add(FlxMath.roundDecimal(subMod.value, 2));
				}
				leText.add("\n");
			}
		}

		var formattedMods = leText.toString();
		if (activeModifiersText.text != formattedMods)
			activeModifiersText.text = formattedMods;
	}

	function regenerateLanePaths() {
		for (path in playfieldRenderer.lanePaths) {
			if (lanePathGroup != null)
				lanePathGroup.remove(path, true);
			else
				remove(path);
			path.destroy();
		}
		playfieldRenderer.lanePaths = [];
		for (pf in 0...playfieldRenderer.playfields.length) {
			for (lane in 0...NoteMovement.totalKeyCount) {
				var path = new LanePathRenderer(playfieldRenderer, lane, pf);
				path.cameras = [camNotes];
				path.visible = check_lanePaths != null ? check_lanePaths.checked : false;
				path.active = path.visible;
				playfieldRenderer.lanePaths.push(path);
				if (lanePathGroup != null)
					lanePathGroup.add(path);
				else
					add(path);
			}
		}
	}

	function addNewEvent(time:Float) {
		var event:Array<Dynamic> = ['ease', [time, 1, 'cubeInOut', ','], [false, 1, 1]];
		if (highlightedEvent != null) // copy over current event data (without acting as a reference)
		{
			try {
				event[EVENT_TYPE] = highlightedEvent[EVENT_TYPE];
				if (event[EVENT_TYPE] == 'ease') {
					event[EVENT_DATA][EVENT_EASETIME] = highlightedEvent[EVENT_DATA][EVENT_EASETIME];
					event[EVENT_DATA][EVENT_EASE] = highlightedEvent[EVENT_DATA][EVENT_EASE];
					event[EVENT_DATA][EVENT_EASEDATA] = highlightedEvent[EVENT_DATA][EVENT_EASEDATA];
				} else {
					event[EVENT_DATA][EVENT_SETDATA] = highlightedEvent[EVENT_DATA][EVENT_SETDATA];
				}
				if (highlightedEvent[EVENT_REPEAT] != null) {
					event[EVENT_REPEAT][EVENT_REPEATBOOL] = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBOOL];
					event[EVENT_REPEAT][EVENT_REPEATCOUNT] = highlightedEvent[EVENT_REPEAT][EVENT_REPEATCOUNT];
					event[EVENT_REPEAT][EVENT_REPEATBEATGAP] = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBEATGAP];
				}
			} catch (_:Dynamic) {
				// keep defaults
			}
		}
		playfieldRenderer.modchart.data.events.push(event);
		hasUnsavedChanges = true;
		return event;
	}

	function getRepeatEventColor(evData:Array<Dynamic>):Int {
		if (evData == null || evData[EVENT_REPEAT] == null || !evData[EVENT_REPEAT][EVENT_REPEATBOOL])
			return FlxColor.WHITE;

		for (entry in repeatEventColorEntries) {
			if (entry.data == evData)
				return entry.color;
		}

		var idx:Int = repeatEventColorEntries.length;
		var col:Int = (idx < REPEAT_COLOR_PALETTE.length)
			? REPEAT_COLOR_PALETTE[idx]
			: FlxColor.fromHSB(FlxG.random.float(0, 360), 0.85, 1.0);
		repeatEventColorEntries.push({data: evData, color: col});
		return col;
	}

	function spawnPooledEventSprite(group:FlxTypedGroup<ModchartEditorEvent>, evData:Array<Dynamic>, alphaVal:Float, col:Int, ?overrideBeat:Null<Float> = null):ModchartEditorEvent {
		var spr = group.recycle(ModchartEditorEvent, () -> new ModchartEditorEvent(evData));
		spr.data = evData;
		spr.overrideBeatTime = overrideBeat;
		spr.alpha = alphaVal;
		spr.color = col;
		spr.revive();
		return spr;
	}

	function updateEventSprites() {
		for (spr in eventSprites.members)
			spr.kill();
		for (spr in repeatEventSprites.members)
			spr.kill();

		for (i in 0...playfieldRenderer.modchart.data.events.length) {
			var evData = playfieldRenderer.modchart.data.events[i];
			var beat:Float = evData[1][0];
			var evColor:Int = getRepeatEventColor(evData);

			if (curBeat > beat - 5 && curBeat < beat + 5)
				spawnPooledEventSprite(eventSprites, evData, 1.0, evColor);
		}

		// Show ghost clones (alpha = 0.4) on beats where the selected event repeats
		if (highlightedEvent != null
			&& highlightedEvent[EVENT_REPEAT] != null
			&& highlightedEvent[EVENT_REPEAT][EVENT_REPEATBOOL] == true) {
			var baseBeat:Float = highlightedEvent[1][0];
			var repCount:Int = Std.int(highlightedEvent[EVENT_REPEAT][EVENT_REPEATCOUNT]);
			var repGap:Float = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBEATGAP];
			var repColor:Int = getRepeatEventColor(highlightedEvent);

			if (repCount > 0 && repGap > 0) {
				for (j in 1...(repCount + 1)) {
					var repBeat:Float = baseBeat + (j * repGap);
					if (curBeat > repBeat - 5 && curBeat < repBeat + 5)
						spawnPooledEventSprite(repeatEventSprites, highlightedEvent, 0.4, repColor, repBeat);
				}
			}
		}
	}

	function deleteEvent() {
		if (highlightedEvent == null)
			return;
		for (i in 0...playfieldRenderer.modchart.data.events.length) {
			if (highlightedEvent == playfieldRenderer.modchart.data.events[i]) {
				playfieldRenderer.modchart.data.events.remove(playfieldRenderer.modchart.data.events[i]);
				dirtyUpdateEvents = true;
				break;
			}
		}
		highlightedEvent = null;
		updateEventSprites();
	}

	override public function beatHit() {
		updateEventSprites();
		// trace("beat hit");
		super.beatHit();
	}

	override public function draw() {
		super.draw();
	}

	public function clearNotesBefore(time:Float) {
		var lo:Int = unspawnIndex;
		var hi:Int = loadedNotes.length;
		while (lo < hi) {
			var mid:Int = (lo + hi) >> 1;
			if (loadedNotes[mid].strumTime + 350 < time)
				lo = mid + 1;
			else
				hi = mid;
		}
		unspawnIndex = lo;

		var i:Int = notes.length - 1;
		while (i >= 0) {
			var daNote:Note = notes.members[i];
			if (daNote.strumTime + 350 < time) {
				daNote.active = false;
				daNote.visible = false;
				notes.remove(daNote, true);
			} else {
				daNote.wasGoodHit = false;
			}
			--i;
		}
	}

	public function clearNotesAfter(time:Float) {
		var i = notes.length - 1;
		while (i >= 0) {
			var daNote:Note = notes.members[i];
			if (daNote.strumTime > time) {
				daNote.active = false;
				daNote.visible = false;
				// daNote.ignoreNote = true;

				// daNote.kill();
				notes.remove(daNote, true);
				// daNote.destroy();
			}
			--i;
		}
	}

	public var addedVocals:Array<String> = [];

	public function generateSong(songData:SongData):Void {
		var songData = PlayState.SONG;
		Conductor.bpm = songData.bpm;

		#if (PSYCH && PSYCHVERSION >= "0.7.3")
		var boyfriendVocals:String = getVocalFromCharacter(PlayState.SONG.player1);
		var dadVocals:String = getVocalFromCharacter(PlayState.SONG.player2);
		#end

		vocals = new SoundGroup();
		#if (PSYCH && PSYCHVERSION >= "0.7.3")
		opponentVocals = new FlxSound();
		#end
		try {
			if (PlayState.SONG.needsVoices) {
				#if LEATHER
				for (character in ['player', 'opponent', PlayState.SONG.player1, PlayState.SONG.player2]) {
					if (vocals.members.length >= 2) {
						break;
					}
					var soundPath:String = Paths.voices(PlayState.SONG.song, PlayState.SONG.specialAudioName ?? PlayState.storyDifficultyStr.toLowerCase(), character,
						PlayState.SONG.player1);
					if (!addedVocals.contains(soundPath)) {
						vocals.add(FlxG.sound.list.add(new FlxSound().loadEmbedded(soundPath)));
						addedVocals.push(soundPath);
					}
				}
				#elseif ((PSYCH && !(PSYCHVERSION >= "0.7")) || !LEATHER)
				vocals.loadEmbedded(Paths.voices(PlayState.SONG.song));
				#end

				#if (PSYCH && PSYCHVERSION >= "0.7.3")
				var normalVocals = Paths.voices(songData.song);
				var playerVocals = Paths.voices(songData.song, (boyfriendVocals == null || boyfriendVocals.length < 1) ? 'Player' : boyfriendVocals);
				vocals.loadEmbedded(playerVocals != null ? playerVocals : normalVocals);

				var oppVocals = Paths.voices(songData.song, (dadVocals == null || dadVocals.length < 1) ? 'Opponent' : dadVocals);
				if (oppVocals != null)
					opponentVocals.loadEmbedded(oppVocals);
				#end
			}
		}

		// FlxG.sound.list.add(vocals);
		// vocals.pitch = playbackRate;
		#if (PSYCH && PSYCHVERSION >= "0.7.3")
		FlxG.sound.list.add(opponentVocals);
		#end

		inst = new FlxSound();
		try {
			inst.loadEmbedded(Paths.inst(PlayState.SONG.song, PlayState.SONG.specialAudioName ?? PlayState.storyDifficultyStr.toLowerCase()));
		}
		editorPosition = inst.time;
		Conductor.songPosition = inst.time;
		FlxG.sound.list.add(inst);

		inst.onComplete = function() {
			// flixel tears the finished sound's channel down right after this
			// callback returns (it also nulls _channel/_sound and removes it from
			// the sound list). Calling pause()/seek on those handles from in here
			// crashes native audio silently, so only flag it: the main update loop
			// rewinds safely on the next frame.
			songEndedFlag = true;
		};

		notes = new FlxTypedGroup<Note>();
		add(notes);

		var noteData:Array<SwagSection>;

		// NEW SHIT
		noteData = songData.notes;

		var playerCounter:Int = 0;

		var daBeats:Int = 0; // Not exactly representative of 'daBeats' lol, just how much it has looped

		// var songName:String = Paths.formatToSongPath(PlayState.SONG.song);

		for (section in noteData) {
			for (songNotes in section.sectionNotes) {
				var daStrumTime:Float = songNotes[0];
				#if LEATHER
				var curOppKeys:Int = initialOpponentKeyCount;
				var curPlrKeys:Int = initialPlayerKeyCount;
				for (mc in maniaChanges) {
					if (daStrumTime >= mc.time) {
						curOppKeys = mc.opponentKeys;
						curPlrKeys = mc.playerKeys;
					}
				}
				var gottaHitNote:Bool = section.mustHitSection;
				if (songNotes[1] >= (!gottaHitNote ? curOppKeys : curPlrKeys))
					gottaHitNote = !section.mustHitSection;
				var daNoteData:Int = Std.int(songNotes[1] % (!gottaHitNote ? curOppKeys : curPlrKeys));
				#else
				var daNoteData:Int = Std.int(songNotes[1] % 4);
				var gottaHitNote:Bool = section.mustHitSection;
				if (songNotes[1] > 3)
					gottaHitNote = !section.mustHitSection;
				#end

				var oldNote:Note;
				if (unspawnNotes.length > 0)
					oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];
				else
					oldNote = null;

				#if PSYCH
				var swagNote:Note = new Note(daStrumTime, daNoteData, oldNote, false);
				swagNote.sustainLength = songNotes[2];
				swagNote.mustPress = gottaHitNote;
				swagNote.gfNote = (section.gfSection && (songNotes[1] < 4));
				swagNote.noteType = songNotes[3];
				#if (PSYCHVERSION >= "0.7")
				if (!Std.isOfType(songNotes[3], String))
					swagNote.noteType = states.editors.ChartingState.noteTypeList[songNotes[3]]; // Backward compatibility + compatibility with Week 7 charts
				#else
				if (!Std.isOfType(songNotes[3], String))
					swagNote.noteType = editors.ChartingState.noteTypeList[songNotes[3]]; // Backward compatibility + compatibility with Week 7 charts
				#end
				#elseif LEATHER
				var targetKeyCount:Int = gottaHitNote ? curPlrKeys : curOppKeys;
				var swagNote:Note = new Note(daStrumTime, daNoteData, oldNote, false, 0, songNotes[4] ?? "default", null, [0], gottaHitNote, false, -1, targetKeyCount);
				swagNote.sustainLength = songNotes[2];
				#end

				swagNote.scrollFactor.set();
				unspawnNotes.push(swagNote);

				#if LEATHER
				var susRealEnd:Float = daStrumTime + swagNote.sustainLength;
				var susStarts:Array<Float> = Conductor.sustainSteps(daStrumTime, swagNote.sustainLength);
				if (susStarts.length == 0 && swagNote.sustainLength > 0) susStarts.push(daStrumTime);

				for (i in 0...susStarts.length) {
					oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

					var susSegStart:Float = susStarts[i];
					var susSegEnd:Float = (i < susStarts.length - 1) ? susStarts[i + 1] : Conductor.sustainPieceEnd(susSegStart, susRealEnd);

					var sustainNote:Note = new Note(
						susSegEnd,
						daNoteData,
						oldNote,
						true,
						0,
						songNotes[4] ?? "default",
						null,
						[0],
						gottaHitNote,
						false,
						-1,
						targetKeyCount
					);
					sustainNote.sustainMs = susSegEnd - susSegStart;
					sustainNote.mustPress = gottaHitNote;
					sustainNote.scrollFactor.set();
					if (i == susStarts.length - 1) {
						if (sustainNote.animation.getByName("holdend") != null)
							sustainNote.animation.play("holdend");
					}
					unspawnNotes.push(sustainNote);
				}
				#else
				final susLength:Float = swagNote.sustainLength / Conductor.stepCrochet;
				final floorSus:Int = Math.floor(susLength);

				if (floorSus > 0) {
					for (susNote in 0...floorSus + 1) {
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						#if PSYCH
						var sustainNote:Note = new Note(daStrumTime + (Conductor.stepCrochet * susNote), daNoteData, oldNote, true);
						sustainNote.mustPress = gottaHitNote;
						#else
						var sustainNote:Note = new Note(daStrumTime + (Std.int(Conductor.stepCrochet) * susNote) + Std.int(Conductor.stepCrochet), daNoteData,
							oldNote, true, 0, songNotes[4] ?? "default", null, [0], gottaHitNote);
						sustainNote.mustPress = gottaHitNote;
						#end
						#if PSYCH
						sustainNote.gfNote = (section.gfSection && (songNotes[1] < 4));
						sustainNote.noteType = swagNote.noteType;
						swagNote.tail.push(sustainNote);
						sustainNote.parent = swagNote;
						#end
						sustainNote.scrollFactor.set();
						if (susNote == floorSus) {
							if (sustainNote.animation.getByName("holdend") != null)
								sustainNote.animation.play("holdend");
						}
						unspawnNotes.push(sustainNote);

						#if PSYCH
						#if (PSYCHVERSION >= "0.7")
						sustainNote.correctionOffset = swagNote.height / 2;
						if (!PlayState.isPixelStage) {
							if (oldNote.isSustainNote) {
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackSpeed;
								oldNote.updateHitbox();
							}

							if (ClientPrefs.data.downScroll)
								sustainNote.correctionOffset = 0;
						} else if (oldNote.isSustainNote) {
							oldNote.scale.y /= playbackSpeed;
							oldNote.updateHitbox();
						}

						if (sustainNote.mustPress)
							sustainNote.x += FlxG.width / 2; // general offset
						else if (ClientPrefs.data.middleScroll) {
							sustainNote.x += 310;
							if (daNoteData > 1) // Up and Right
								sustainNote.x += FlxG.width / 2 + 25;
						}
						#else
						if (sustainNote.mustPress)
							sustainNote.x += FlxG.width / 2; // general offset
						else if (ClientPrefs.middleScroll) {
							sustainNote.x += 310;
							if (daNoteData > 1) // Up and Right
								sustainNote.x += FlxG.width / 2 + 25;
						}
						#end
						#end
					}
				}
				#end

				#if PSYCH
				if (swagNote.mustPress) {
					swagNote.x += FlxG.width / 2; // general offset
				}
				#if (PSYCHVERSION >= "0.7")
				else if (ClientPrefs.data.middleScroll)
				#else
				else if (ClientPrefs.middleScroll)
				#end
				{
					swagNote.x += 310;
					if (daNoteData > 1) // Up and Right
						swagNote.x += FlxG.width / 2 + 25;
				}
				#end
			}

			daBeats += 1;
		}

		#if LEATHER
		if (PlayState.SONG != null) {
			PlayState.SONG.keyCount = initialOpponentKeyCount;
			PlayState.SONG.playerKeyCount = initialPlayerKeyCount;
		}
		#end

		unspawnNotes.sort(sortByTime);
		loadedNotes = unspawnNotes.copy();
		generatedMusic = true;
	}

	public function updateKeyCountForTime(time:Float):Void {
		#if LEATHER
		var targetOpp:Int = initialOpponentKeyCount;
		var targetPlr:Int = initialPlayerKeyCount;
		for (mc in maniaChanges) {
			if (time >= mc.time) {
				targetOpp = mc.opponentKeys;
				targetPlr = mc.playerKeys;
			}
		}

		if (targetOpp != currentEditorOpponentKeyCount || targetPlr != currentEditorPlayerKeyCount) {
			currentEditorOpponentKeyCount = targetOpp;
			currentEditorPlayerKeyCount = targetPlr;
			PlayState.SONG.keyCount = targetOpp;
			PlayState.SONG.playerKeyCount = targetPlr;

			playerStrums.clear();
			opponentStrums.clear();
			strumLineNotes.clear();

			if (check_middlescroll != null && check_middlescroll.checked) {
				generateStaticArrows(50, false);
				generateStaticArrows(0.5, true);
			} else {
				generateStaticArrows(0, false);
				generateStaticArrows(1, true);
			}

			NoteMovement.getDefaultStrumPosEditor(this);
			if (playfieldRenderer != null) {
				playfieldRenderer.modifierTable.reconstructTable();
				regenerateLanePaths();
			}
			dirtyUpdateNotes = true;
		}
		#end
	}

	public inline function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int {
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);
	}

	function generateStaticArrows(pos:Float, ?isPlayer:Bool = false, ?showReminders:Bool = true):Void {
		var usedKeyCount:Int = isPlayer ? PlayState.SONG.playerKeyCount : PlayState.SONG.keyCount;

		for (i in 0...usedKeyCount) {
			var babyArrow:StrumNote = new StrumNote(0, strumLine.y, i, PlayState.SONG.ui_Skin, ui_settings, mania_size, usedKeyCount, pos);
			babyArrow.scrollFactor.set();
			babyArrow.x += (babyArrow.width
				+ (2 + Std.parseFloat(mania_gap[usedKeyCount - 1]))) * Math.abs(i)
				+ Std.parseFloat(mania_offset[usedKeyCount - 1]);
			babyArrow.y = strumLine.y - (babyArrow.height / 2);

			babyArrow.ID = i;

			if (isPlayer)
				playerStrums.add(babyArrow);
			else
				opponentStrums.add(babyArrow);

			babyArrow.x += 100 - ((usedKeyCount - 4) * 16) + (usedKeyCount >= 10 ? 30 : 0);
			babyArrow.x += ((FlxG.width / 2) * pos);

			strumLineNotes.add(babyArrow);
		}
	}

	#if (PSYCH && PSYCHVERSION >= "0.7.3")
	function getVocalFromCharacter(char:String) {
		try {
			var path:String = Paths.getPath('characters/$char.json', TEXT, null, true);
			#if MODS_ALLOWED
			var character:Dynamic = Json.parse(File.getContent(path));
			#else
			var character:Dynamic = Json.parse(Assets.getText(path));
			#end
			return character.vocals_file;
		}
		return null;
	}
	#end

	public static function createGrid(CellWidth:Int, CellHeight:Int, Width:Int, Height:Int):BitmapData {
		// How many cells can we fit into the width/height? (round it UP if not even, then trim back)
		var Color1 = FlxColor.GRAY; // quant colors!!!
		var Color2 = FlxColor.WHITE;
		// var Color3 = FlxColor.LIME;
		var rowColor:Int = Color1;
		var lastColor:Int = Color1;
		var grid:BitmapData = new BitmapData(Width, Height, true);

		// grid.lock();

		// FlxDestroyUtil.dispose(grid);

		// grid = null;

		// If there aren't an even number of cells in a row then we need to swap the lastColor value
		var y:Int = 0;
		var timesFilled:Int = 0;
		while (y <= Height) {
			var x:Int = 0;
			while (x <= Width) {
				if (timesFilled % 2 == 0)
					lastColor = Color1;
				else if (timesFilled % 2 == 1)
					lastColor = Color2;
				grid.fillRect(new Rectangle(x, y, CellWidth, CellHeight), lastColor);
				// grid.unlock();
				timesFilled++;

				x += CellWidth;
			}

			y += CellHeight;
		}

		return grid;
	}

	var currentModifier:Array<Dynamic> = null;
	var modNameInputText:FlxInputText;
	var modClassInputText:FlxInputText;
	var explainText:FlxText;
	var modTypeInputText:FlxInputText;
	var playfieldStepper:FlxUINumericStepper;
	var targetLaneInputText:FlxInputText;
	var modifierDropDown:FlxUIDropDownMenu;
	var mods:Array<String> = [];
	var subMods:Array<String> = [""];

	public function updateModList() {
		mods = [];
		for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
			mods.push(playfieldRenderer.modchart.data.modifiers[i][MOD_NAME]);
		if (mods.length == 0)
			mods.push('');
		modifierDropDown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(mods, true));
		eventModifierDropDown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(mods, true));
	}

	public function updateSubModList(modName:String) {
		subMods = [""];
		if (playfieldRenderer.modifierTable.modifiers.exists(modName)) {
			var mod = playfieldRenderer.modifierTable.modifiers.get(modName);
			for (subModName => subMod in mod.subValues) {
				var norm = mod.normalizeSubModName(subModName);
				if (!subMods.contains(norm))
				subMods.push(norm);
			}
		}
		subModDropDown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(subMods, true));
	}

	public function setupModifierUI() {
		var tab_group = new FlxUI(null, UI_box);
		tab_group.name = "Modifiers";

		for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
			mods.push(playfieldRenderer.modchart.data.modifiers[i][MOD_NAME]);

		if (mods.length == 0)
			mods.push('');

		modifierDropDown = new FlxUIDropDownMenu(25, 50, FlxUIDropDownMenu.makeStrIdLabelArray(mods, true), function(mod:String) {
			var modName = mods[Std.parseInt(mod)];
			for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
				if (playfieldRenderer.modchart.data.modifiers[i][MOD_NAME] == modName)
					currentModifier = playfieldRenderer.modchart.data.modifiers[i];

			if (currentModifier != null) {
				// trace(currentModifier);
				modNameInputText.text = currentModifier[MOD_NAME];
				modClassInputText.text = currentModifier[MOD_CLASS];
				modTypeInputText.text = currentModifier[MOD_TYPE];
				playfieldStepper.value = currentModifier[MOD_PF];
				if (currentModifier[MOD_LANE] != null)
					targetLaneInputText.text = Std.string(currentModifier[MOD_LANE]);
				if (modClassInputText.text != '')
					explainText.text = ('Current Modifier: ${modClassInputText.text}, Explaination: ' + modifierExplain(modClassInputText.text));
			}
		});

		var refreshModifiers:FlxButton = new FlxButton(25 + modifierDropDown.width + 10, modifierDropDown.y, 'Refresh Modifiers', function() {
			updateModList();
		});
		refreshModifiers.scale.y *= 1.5;
		refreshModifiers.updateHitbox();

		var saveModifier:FlxButton = new FlxButton(refreshModifiers.x, refreshModifiers.y + refreshModifiers.height + 20, 'Save Modifier', function() {
			var alreadyExists = false;
			for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
				if (playfieldRenderer.modchart.data.modifiers[i][MOD_NAME] == modNameInputText.text) {
					playfieldRenderer.modchart.data.modifiers[i] = [
						modNameInputText.text,
						modClassInputText.text,
						modTypeInputText.text,
						playfieldStepper.value,
						targetLaneInputText.text
					];
					alreadyExists = true;
				}

			if (!alreadyExists) {
				playfieldRenderer.modchart.data.modifiers.push([
					modNameInputText.text,
					modClassInputText.text,
					modTypeInputText.text,
					playfieldStepper.value,
					targetLaneInputText.text
				]);
			}
			dirtyUpdateModifiers = true;
			updateModList();
			hasUnsavedChanges = true;
		});

		var removeModifier:FlxButton = new FlxButton(saveModifier.x, saveModifier.y + saveModifier.height + 20, 'Remove Modifier', function() {
			for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
				if (playfieldRenderer.modchart.data.modifiers[i][MOD_NAME] == modNameInputText.text) {
					playfieldRenderer.modchart.data.modifiers.remove(playfieldRenderer.modchart.data.modifiers[i]);
				}
			dirtyUpdateModifiers = true;
			updateModList();
			hasUnsavedChanges = true;
		});
		removeModifier.scale.y *= 1.5;
		removeModifier.updateHitbox();

		modNameInputText = new FlxInputText(modifierDropDown.x + 300, modifierDropDown.y, 160, '', 8);
		modClassInputText = new FlxInputText(modifierDropDown.x + 500, modifierDropDown.y, 160, '', 8);
		explainText = new FlxText(modifierDropDown.x + 200, modifierDropDown.y + 200, 160, '', 8);
		modTypeInputText = new FlxInputText(modifierDropDown.x + 700, modifierDropDown.y, 160, '', 8);
		playfieldStepper = new FlxUINumericStepper(modifierDropDown.x + 900, modifierDropDown.y, 1, -1, -1, 100, 0);
		targetLaneInputText = new FlxInputText(modifierDropDown.x + 800,modifierDropDown.y + 300,150,"",8);

		textBlockers.push(targetLaneInputText);

		textBlockers.push(modNameInputText);
		textBlockers.push(modClassInputText);
		textBlockers.push(modTypeInputText);
		scrollBlockers.push(modifierDropDown);

		var modClassList:Array<String> = [];
		for (i in 0...modifierList.length) {
			modClassList.push(Std.string(modifierList[i]).replace("modcharting.", ""));
		}

		var modClassDropDown = new FlxUIDropDownMenu(modClassInputText.x, modClassInputText.y + 30, FlxUIDropDownMenu.makeStrIdLabelArray(modClassList, true),
			function(mod:String) {
				modClassInputText.text = modClassList[Std.parseInt(mod)];
				if (modClassInputText.text != '')
					explainText.text = ('Current Modifier: ${modClassInputText.text}, Explaination: ' + modifierExplain(modClassInputText.text));
			});
		centerXToObject(modClassInputText, modClassDropDown);
		var modTypeList = ["All", "Player", "Opponent", "Lane"];
		var modTypeDropDown = new FlxUIDropDownMenu(modTypeInputText.x, modClassInputText.y + 30, FlxUIDropDownMenu.makeStrIdLabelArray(modTypeList, true),
			function(mod:String) {
				modTypeInputText.text = modTypeList[Std.parseInt(mod)];
			});
		centerXToObject(modTypeInputText, modTypeDropDown);
		centerXToObject(modTypeInputText, explainText);

		scrollBlockers.push(modTypeDropDown);
		scrollBlockers.push(modClassDropDown);

		activeModifiersText = new FlxText(50, 180);
		tab_group.add(activeModifiersText);

		tab_group.add(modNameInputText);
		tab_group.add(modClassInputText);
		tab_group.add(explainText);
		tab_group.add(modTypeInputText);
		tab_group.add(playfieldStepper);
		tab_group.add(targetLaneInputText);

		tab_group.add(refreshModifiers);
		tab_group.add(saveModifier);
		tab_group.add(removeModifier);

		tab_group.add(makeLabel(modNameInputText, 0, -15, "Modifier Name"));
		tab_group.add(makeLabel(modClassInputText, 0, -15, "Modifier Class"));
		tab_group.add(makeLabel(explainText, 0, -15, "Modifier Explaination:"));
		tab_group.add(makeLabel(modTypeInputText, 0, -15, "Modifier Type"));
		tab_group.add(makeLabel(playfieldStepper, 0, -15, "Playfield (-1 = all)"));
		tab_group.add(makeLabel(targetLaneInputText, 0, -15, "Target Lane(s)"));
		tab_group.add(makeLabel(playfieldStepper, 0, 15, "Playfield number starts at 0!"));

		tab_group.add(modifierDropDown);
		tab_group.add(modClassDropDown);
		tab_group.add(modTypeDropDown);
		UI_box.addGroup(tab_group);
	}

	// Thanks to glowsoony for the idea lol
	static var _modifierExplainMap:Map<String,String> = null;
	public function modifierExplain(modifiersName:String):String {
		if (_modifierExplainMap == null) {
			_modifierExplainMap = [
			'DrunkXModifier' => "Modifier used to do a wave at X poss of the notes and targets",
			'DrunkYModifier' => "Modifier used to do a wave at Y poss of the notes and targets",
			'DrunkZModifier' => "Modifier used to do a wave at Z (Far, Close) poss of the notes and targets",
			'SchmovinDrunkXModifier' => "Port of the drunk modifier from Schmovin (X axis)",
			'SchmovinDrunkYModifier' => "Port of the drunk modifier from Schmovin (Y axis)",
			'SchmovinDrunkZModifier' => "Port of the drunk modifier from Schmovin (Z axis)",
			'SchmovinTipsyXModifier' => "Port of the tipsy modifier from Schmovin (X axis)",
			'SchmovinTipsyYModifier' => "Port of the tipsy modifier from Schmovin (Y axis)",
			'SchmovinTipsyZModifier' => "Port of the tipsy modifier from Schmovin (Z axis)",
			'TipsyXModifier' => "Modifier similar to DrunkX but don't affect notes poss",
			'TipsyYModifier' => "Modifier similar to DrunkY but don't affect notes poss",
			'TipsyZModifier' => "Modifier similar to DrunkZ but don't affect notes poss",
			'ReverseModifier' => "Flip the scroll type (Upscroll/Downscroll)",
			'SplitModifier' => "Flip the scroll type (HalfUpscroll/HalfDownscroll)",
			'CrossModifier' => "Flip the scroll type (Upscroll/Downscroll/Downscroll/Upscroll)",
			'AlternateModifier' => "Flip the scroll type (Upscroll/Downscroll/Upscroll/Downscroll)",
			'IncomingAngleModifier' => "Modifier that changes how notes come to the target (if X and Y aplied it will use Z)",
			'RotateModifier' => "Modifier used to rotate the lanes poss between a value aplied with rotatePoint (can be used with Y and X)",
			'StrumLineRotateModifier' => "Modifier similar to RotateModifier but this one doesn't need a extra value (can be used with Y, X and Z)",
			'BumpyModifier' => "Modifier used to make notes jump a bit in their own Perspective poss",
			'XModifier' => "Moves notes and targets X",
			'XMModifier' => "Moves notes and targets X (Only activates in middlescroll)",
			'YModifier' => "Moves notes and targets Y",
			'YDModifier' => "Moves notes and targets Y (Automatically reverses in downscroll)",
			'ZModifier' => "Moves notes and targets Z (Far, Close)",
			'PitchModifier' => "Rotates notes around the X axis",
			'YawModifier' => "Rotates notes around the Y axis",
			'ConfusionModifier' => "Rotates notes around the Z axis",
			'AngleXModifier' => "Rotates notes and strums around the X axis (subValue: roll)",
			'AngleYModifier' => "Rotates notes and strums around the Y axis (subValue: twirl)",
			'NoteRotXModifier' => "Rotates the strum group and its notes in 3D around the strumset's own X axis",
			'NoteRotYModifier' => "Rotates the strum group and its notes in 3D around the strumset's own Y axis",
			'PlayfieldRotModifier' => "Rotates the entire 3D playfield around screen center (subValues: x, y, z)",
			'ExpandModifier' => "Pulses scroll speed with cosine over time (subValue: speed)",
			'CenteredModifier' => "Moves receptors and notes toward vertical screen center (both: alternates upscroll/downscroll per lane)",
			'RandomVanishModifier' => "Fades notes out around center line (subValue: offset)",
			'RandomSpeedModifier' => "Deterministic per-note speed multiplier",
			'LaneStepZModifier' => "Spaces each column in Z depth using NoteMovement.keyCount (respects lane system)",
			'DizzyModifier' => "Changes notes angle making a visual on them",
			'ScaleModifier' => "Modifier used to make notes and targets bigger or smaller",
			'ScaleXModifier' => "Modifier used to make notes and targets bigger or smaller (Only in X)",
			'ScaleYModifier' => "Modifier used to make notes and targets bigger or smaller (Only in Y)",
			'SpeedModifier' => "Modifier used to make notes be faster or slower",
			'StealthModifier' => "Modifier used to change notes and targets alpha",
			'NoteStealthModifier' => "Modifier used to change notes alpha",
			'LaneStealthModifier' => "Modifier used to change targets alpha",
			'InvertModifier' => "Modifier used to invert notes and targets X poss (down/left/right/up)",
			'FlipModifier' => "Modifier used to flip notes and targets X poss (right/up/down/left)",
			'MiniModifier' => "Modifier similar to ScaleModifier but this one does Z perspective",
			'ShrinkModifier' => "Modifier used to add a boost of the notes (the more value the less scale it will be at the start)",
			'BeatXModifier' => "Modifier used to move notes and targets X with a small jump effect",
			'BeatYModifier' => "Modifier used to move notes and targets Y with a small jump effect",
			'BeatZModifier' => "Modifier used to move notes and targets Z with a small jump effect",
			'BounceXModifier' => "Modifier similar to beatX but it only affect notes X with a jump effect",
			'BounceYModifier' => "Modifier similar to beatY but it only affect notes Y with a jump effect",
			'BounceZModifier' => "Modifier similar to beatZ but it only affect notes Z with a jump effect",
			'StrumBounceXModifier' => 'Bounces the strumline across the X axis.',
			'StrumBounceYModifier' => 'Bounces the strumline across the Y axis.',
			'StrumBounceZModifier' => 'Bounces the strumline across the Z axis.',
			'EaseCurveModifier' => "This enables the EaseModifiers",
			'EaseCurveXModifier' => "Modifier similar to IncomingAngleMod (X), it will make notes come faster at X poss",
			'EaseCurveYModifier' => "Modifier similar to IncomingAngleMod (Y), it will make notes come faster at Y poss",
			'EaseCurveZModifier' => "Modifier similar to IncomingAngleMod (X+Y), it will make notes come faster at Z perspective",
			'EaseCurveScaleModifier' => "Modifier similar to All easeCurve, it will make notes scale change, usually next to target",
			'EaseCurveAngleModifier' => "Modifier similar to All easeCurve, it will make notes angle change, usually next to target",
			'InvertSineModifier' => "Modifier used to do a curve in the notes it will be different for notes (Down and Right / Left and Up)",
			'BoostModifier' => "Modifier used to make notes come faster to target",
			'BrakeModifier' => "Modifier used to make notes come slower to target",
			'BoomerangModifier' => "Modifier used to make notes come in reverse to target",
			'WaveingModifier' => "Modifier used to make notes come faster and slower to target",
			'SustainTrapezoidModifier' => "Modifier used to shape sustain note frames into an isosceles trapezoid",
			'SustainConnectModifier' => "Connects consecutive sustain notes across lanes with a seamless 50/50 diagonal slide (SAU-style). SubMods: tolerance.",
			'JumpModifier' => "Modifier used to make notes and target jump",
			'WaveXModifier' => "Modifier similar to drunkX but this one will simulate a true wave in X (don't affect the notes)",
			'WaveYModifier' => "Modifier similar to drunkY but this one will simulate a true wave in Y (don't affect the notes)",
			'WaveZModifier' => "Modifier similar to drunkZ but this one will simulate a true wave in Z (don't affect the notes)",
			'TimeStopModifier' => "Modifier used to stop the notes at the top/bottom part of your screen to make it hard to read",
			'StrumAngleModifier' => "Modifier combined between strumRotate, Confusion, IncomingAngleY, making a rotation easily",
			'JumpTargetModifier' => "Modifier similar to jump but only target aplied",
			'JumpNotesModifier' => "Modifier similar to jump but only notes aplied",
			'EaseXModifier' => "Modifier used to make notes go left to right on the screen",
			'EaseYModifier' => "Modifier used to make notes go up to down on the screen",
			'EaseZModifier' => "Modifier used to make notes go far to near right on the screen",
			'HiddenModifier' => "Modifier used to make an alpha boost on notes",
			'SuddenModifier' => "Modifier used to make an alpha brake on notes",
			'VanishModifier' => "Modifier fushion between sudden and hidden",
			'SkewModifier' => "Modifier used to make note effects (skew)",
			'SkewXModifier' => "Modifier based from SkewModifier but only in X",
			'SkewYModifier' => "Modifier based from SkewModifier but only in Y",
			'NotesModifier' => "Modifier based from other modifiers but only affects notes and no targets",
			'LanesModifier' => "Modifier based from other modifiers but only affects targets and no notes",
			'StrumsModifier' => "Modifier based from other modifiers but affects targets and notes",
			'TanDrunkXModifier' => "Modifier similar to drunk but uses tan instead of sin in X",
			'TanDrunkYModifier' => "Modifier similar to drunk but uses tan instead of sin in Y",
			'TanDrunkZModifier' => "Modifier similar to drunk but uses tan instead of sin in Z",
			'TanWaveXModifier' => "Modifier similar to wave but uses tan instead of sin in X",
			'TanWaveYModifier' => "Modifier similar to wave but uses tan instead of sin in Y",
			'TanWaveZModifier' => "Modifier similar to wave but uses tan instead of sin in Z",
			'TwirlModifier' => "Modifier that makes the notes incoming rotating in a circle in X",
			'RollModifier' => "Modifier that makes the notes incoming rotating in a circle in Y",
			'BlinkModifier' => "Modifier that makes the notes alpha go to 0 and go back to 1 constantly",
			'CosecantXModifier' => "Modifier similar to TanDrunk but uses cosecant instead of tan in X",
			'CosecantYModifier' => "Modifier similar to TanDrunk but uses cosecant instead of tan in Y",
			'CosecantZModifier' => "Modifier similar to TanDrunk but uses cosecant instead of tan in Z",
			'TanDrunkAngleModifier' => "Modifier similar to TanDrunk but in angle",
			'DrunkAngleModifier' => "Modifier similar to Drunk but in angle",
			'WaveAngleModifier' => "Modifier similar to Wave but in angle",
			'TanWaveAngleModifier' => "Modifier similar to TanWave but in angle",
			'ShakyNotesModifier' => "Modifier used to make notes shake in their on possition",
			'TordnadoModifier' => "Modifier similar to invertSine, but notes will do their own path instead",
			'ArrowPath' => "This modifier its able to make custom paths for the mods so this should be a very helpful tool",
			'ColorTransformRed' => "Alters the color transform of a note on the red channel (0-255)",
			'ColorTransformGreen' => "Alters the color transform of a note on the green channel (0-255)",
			'ColorTransformBlue' => "Alters the color transform of a note on the blue channel (0-255)",
			'ColorTransformRainbow' => "Alters the note color transform with a dynamic rainbow cycle. SubMods: speed, spread.",
			'ColorTransformRainbowModifier' => "Alters the note color transform with a dynamic rainbow cycle. SubMods: speed, spread.",
			'ColorFillRed' => "Fills the note with solid red color (silhouette effect like setActorColorTrans)",
			'ColorFillGreen' => "Fills the note with solid green color (silhouette effect like setActorColorTrans)",
			'ColorFillBlue' => "Fills the note with solid blue color (silhouette effect like setActorColorTrans)",
			'ColorFillAlpha' => "Controls the blend/alpha intensity of the color fill (0.0 = normal note, 1.0 = solid fill). Can be tweened smoothly.",
			'ColorFillModifier' => "Fills notes with a custom solid color (subvalues: r, g, b, alpha). Silhouette effect like setActorColorTrans.",
			'ColorFill' => "Fills notes with a custom solid color (subvalues: r, g, b, alpha). Silhouette effect like setActorColorTrans.",
			'ColorFillRainbow' => "Fills notes with a dynamic rainbow silhouette. SubMods: speed, spread, alpha.",
			'ColorFillRainbowModifier' => "Fills notes with a dynamic rainbow silhouette. SubMods: speed, spread, alpha.",
			'SpiralXModifier' => "Makes notes move in a spiral (X axis).  Best combined with reverse 0.5 and flip 0.5.",
			'SpiralYModifier' => "Makes notes move in a spiral (Y axis).  Best combined with reverse 0.5 and flip 0.5.",
			'SpiralZModifier' => "Makes notes move in a spiral (Z axis).  Best combined with reverse 0.5 and flip 0.5.",
			'RingModifier' => "Makes notes orbit in a 3D ring/hoop shape. SubMods: speed (rotation speed), amplitude (ring radius).",
			'TrailModifier' => "Creates fading ghost trails behind each note as it scrolls. SubMods: segments (ghost count), spacing (distance between ghosts), speed, alpha (starting opacity).",
			'CopySpriteModifier' => "When active (1), creates fading ghost copies of colored notes as they reach the strum. SubMods: x, y, z, alpha, amount, duration, scale, scaleX, scaleY, angle, angleX, angleY, angleZ, skewX, skewY, applyMods.",
			'CopyNoteModifier' => "Alias de CopySpriteModifier.",
			'CopyStrumModifier' => "Copies the static idle strum sprite. Events create fading trail ghosts. SubMods: x, y, z, alpha, amount, scale, scaleX, scaleY, angle, angleX, angleY, angleZ, skewX, skewY, forceStatic, applyMods.",
			'WormModifier' => "Filas completas de strums fantasma que se extienden a la derecha. SubMods: spacing (separación entre filas), count (total de copias), speed (velocidad de scroll).",
			'SawtoothModifier' => "Makes notes move in a sawtooth.",
			'DigitalModifier' => "Makes notes move in a digital pattern.",
			'ZigZagModifier' => "Makes notes move in a zigzag pattern.",
			'SquareModifier' => "Makes notes move in a square.",
			'InfiniteFormModifier' => "Makes notes move in an infinity shape. SubMods: speed, amplitude, phase.",
			];
		}
		var r = _modifierExplainMap.get(modifiersName);
		return r != null ? r : "Unknown Modifer";
	}

	public function findCorrectModData(data:Array<Dynamic>) // the data is stored at different indexes based on the type (maybe should have kept them the same)
	{
		switch (data[EVENT_TYPE]) {
			case "ease":
				return data[EVENT_DATA][EVENT_EASEDATA];
			case "set":
				return data[EVENT_DATA][EVENT_SETDATA];
		}
		return null;
	}

	public function setCorrectModData(data:Array<Dynamic>, dataStr:String) {
		switch (data[EVENT_TYPE]) {
			case "ease":
				data[EVENT_DATA][EVENT_EASEDATA] = dataStr;
			case "set":
				data[EVENT_DATA][EVENT_SETDATA] = dataStr;
		}
		return data;
	}

	// TODO: fix this shit
	public function convertModData(data:Array<Dynamic>, newType:String) {
		switch (data[EVENT_TYPE]) // convert stuff over i guess
		{
			case "ease":
				if (newType == 'set') {
					var temp:Array<Dynamic> = [
						newType,
						[data[EVENT_DATA][EVENT_TIME], data[EVENT_DATA][EVENT_EASEDATA],],
						data[EVENT_REPEAT]
					];
					data = temp.copy();
				}
			case "set":
				if (newType == 'ease') {
					var temp:Array<Dynamic> = [
						newType,
						[data[EVENT_DATA][EVENT_TIME], 1, "linear", data[EVENT_DATA][EVENT_SETDATA],],
						data[EVENT_REPEAT]
					];
					data = temp.copy();
				}
		}
		// trace(data);
		return data;
	}

	public function updateEventModData(shitToUpdate:String, isMod:Bool) {
		var data = getCurrentEventInData();
		if (data != null) {
			var dataStr:String = findCorrectModData(data);
			var dataSplit = ModchartUtil.splitArgs(dataStr, false);
			// the way the data works is it goes "value,mod,value,mod,....." and goes on forever, so it has to deconstruct and reconstruct to edit it and shit

			dataSplit[(getEventModIndex() * 2) + (isMod ? 1 : 0)] = shitToUpdate;
			dataStr = stringifyEventModData(dataSplit);
			data = setCorrectModData(data, dataStr);
		}
	}

	public function getEventModData(isMod:Bool):String {
		var data = getCurrentEventInData();
		if (data != null) {
			var dataStr:String = findCorrectModData(data);
			if (dataStr != null) {
				var dataSplit = ModchartUtil.splitArgs(dataStr, false);
				var val = dataSplit[(getEventModIndex() * 2) + (isMod ? 1 : 0)];
				if (val != null) return val;
			}
		}
		return "";
	}

	public function stringifyEventModData(dataSplit:Array<String>):String {
		var dataStr = "";
		for (i in 0...dataSplit.length) {
			dataStr += dataSplit[i];
			if (i < dataSplit.length - 1)
				dataStr += ',';
		}
		return dataStr;
	}

	public function addNewModData() {
		var data = getCurrentEventInData();
		if (data != null) {
			var dataStr:String = findCorrectModData(data);
			dataStr += ",,"; // just how it works lol
			data = setCorrectModData(data, dataStr);
		}
		return data;
	}

	public function removeModData() {
		var data = getCurrentEventInData();
		if (data != null) {
			if (selectedEventDataStepper.max > 0) // dont remove if theres only 1
			{
				var dataStr:String = findCorrectModData(data);
				var dataSplit = ModchartUtil.splitArgs(dataStr, false);
				dataSplit.resize(dataSplit.length - 2); // remove last 2 things
				dataStr = stringifyEventModData(dataSplit);
				data = setCorrectModData(data, dataStr);
			}
		}
		return data;
	}



	public var eventModInputText:FlxInputText;
	public var eventValueInputText:FlxInputText;
	public var eventDataInputText:FlxInputText;
	public var eventModifierDropDown:FlxUIDropDownMenu;
	public var eventTypeDropDown:FlxUIDropDownMenu;
	public var eventEaseInputText:FlxInputText;
	public var eventTimeInputText:FlxInputText;
	public var eventTimeStepper:FlxUINumericStepper;
	public var selectedEventDataStepper:FlxUINumericStepper;
	public var repeatCheckbox:FlxUICheckBox;
	public var repeatBeatGapStepper:FlxUINumericStepper;
	public var repeatCountStepper:FlxUINumericStepper;
	public var easeDropDown:FlxUIDropDownMenu;
	public var subModDropDown:FlxUIDropDownMenu;
	public var builtInModDropDown:FlxUIDropDownMenu;
	public var stackedEventStepper:FlxUINumericStepper;

	public function setupEventUI() {
		var tab_group = new FlxUI(null, UI_box);
		tab_group.name = "Events";

		repeatCheckbox = new FlxUICheckBox(950, 50, null, null, "Repeat Event?");
		repeatCheckbox.checked = false;
		repeatCheckbox.callback = function() {
			var data = getCurrentEventInData();
			if (data != null) {
				data[EVENT_REPEAT][EVENT_REPEATBOOL] = repeatCheckbox.checked;
				highlightedEvent = data;
				dirtyUpdateEvents = true;
				hasUnsavedChanges = true;
			}
		}
		repeatBeatGapStepper = new FlxUINumericStepper(950, 100, 0.25, 0, 0, 9999, 3);
		repeatBeatGapStepper.name = 'repeatBeatGap';
		repeatCountStepper = new FlxUINumericStepper(950, 150, 1, 1, 1, 9999, 3);
		repeatCountStepper.name = 'repeatCount';
		centerXToObject(repeatCheckbox, repeatBeatGapStepper);
		centerXToObject(repeatCheckbox, repeatCountStepper);

		eventTimeStepper = new FlxUINumericStepper(850, 50, 0.25, 0, -9999, 9999, 3);
		eventTimeStepper.name = 'eventTime';

		eventModInputText = new FlxInputText(25, 50, 160, '', 8);
		eventModInputText.onTextChange.add((str:String, str2:String) -> {
			updateEventModData(eventModInputText.text, true);
			var data = getCurrentEventInData();
			if (data != null) {
				highlightedEvent = data;
				eventDataInputText.text = findCorrectModData(data) ?? "";
				dirtyUpdateEvents = true;
				hasUnsavedChanges = true;
			}
		});
		eventValueInputText = new FlxInputText(25 + 200, 50, 160, '', 8);
		eventValueInputText.onTextChange.add((str:String, str2:String) -> {
			updateEventModData(eventValueInputText.text, false);
			var data = getCurrentEventInData();
			if (data != null) {
				highlightedEvent = data;
				eventDataInputText.text = findCorrectModData(data) ?? "";
				dirtyUpdateEvents = true;
				hasUnsavedChanges = true;
			}
		});

		selectedEventDataStepper = new FlxUINumericStepper(25 + 400, 50, 1, 0, 0, 0, 0);
		selectedEventDataStepper.name = "selectedEventMod";

		stackedEventStepper = new FlxUINumericStepper(25 + 400, 200, 1, 0, 0, 0, 0);
		stackedEventStepper.name = "stackedEvent";

		var addStacked:FlxButton = new FlxButton(stackedEventStepper.x, stackedEventStepper.y + 30, 'Add', function() {
			var data = getCurrentEventInData();
			if (data != null) {
				var event = addNewEvent(data[EVENT_DATA][EVENT_TIME]);
				highlightedEvent = event;
				onSelectEvent();
				updateEventSprites();
				dirtyUpdateEvents = true;
			}
		});
		centerXToObject(stackedEventStepper, addStacked);

		eventTypeDropDown = new FlxUIDropDownMenu(25 + 500, 50, FlxUIDropDownMenu.makeStrIdLabelArray(eventTypes, true), function(mod:String) {
			var et = eventTypes[Std.parseInt(mod)];
			var data = getCurrentEventInData();
			if (data != null) {
				// if (data[EVENT_TYPE] != et)
				var converted = convertModData(data, et);
				var idx = playfieldRenderer.modchart.data.events.indexOf(data);
				if (idx != -1) {
					playfieldRenderer.modchart.data.events[idx] = converted;
					highlightedEvent = converted;
				} else {
					highlightedEvent = converted;
				}
			}
			eventEaseInputText.alpha = (et == 'ease') ? 1 : 0.5;
			dirtyUpdateEvents = true;
			hasUnsavedChanges = true;
		});
		eventEaseInputText = new FlxInputText(25 + 650, 50 + 100, 160, '', 8);
		eventTimeInputText = new FlxInputText(25 + 650, 50, 160, '', 8);
		eventEaseInputText.onTextChange.add((str:String, str2:String) -> {
			var data = getCurrentEventInData();
			if (data != null) {
				if (data[EVENT_TYPE] == 'ease')
					data[EVENT_DATA][EVENT_EASE] = eventEaseInputText.text;
			}
			dirtyUpdateEvents = true;
			hasUnsavedChanges = true;
		});
		eventTimeInputText.onTextChange.add((str:String, str2:String) -> {
			var data = getCurrentEventInData();
			if (data != null) {
				if (data[EVENT_TYPE] == 'ease')
					data[EVENT_DATA][EVENT_EASETIME] = eventTimeInputText.text;
			}
			dirtyUpdateEvents = true;
			hasUnsavedChanges = true;
		});

			easeDropDown = new FlxUIDropDownMenu(25, eventEaseInputText.y + 30, FlxUIDropDownMenu.makeStrIdLabelArray(easeList, true), function(ease:String) {
			var easeStr = easeList[Std.parseInt(ease)];
			eventEaseInputText.text = easeStr;
			eventEaseInputText.onTextChange.dispatch("", ""); // make sure it updates
			hasUnsavedChanges = true;
			tweenPreview.ease = ModchartUtil.getFlxEaseByString(easeStr);
		});
		centerXToObject(eventEaseInputText, easeDropDown);

		tweenPreview.x = easeDropDown.x;
		tweenPreview.y = easeDropDown.y + 75;
		tweenPreview.ease = ModchartUtil.getFlxEaseByString(easeList[0]);

		eventModifierDropDown = new FlxUIDropDownMenu(25, 50 + 20, FlxUIDropDownMenu.makeStrIdLabelArray(mods, true), function(mod:String) {
			var modName = mods[Std.parseInt(mod)];
			eventModInputText.text = modName;
			updateSubModList(modName);
			subModDropDown.selectedLabel = "";
			eventModInputText.onTextChange.dispatch("", ""); // make sure it updates
			hasUnsavedChanges = true;
		});
		centerXToObject(eventModInputText, eventModifierDropDown);

		subModDropDown = new FlxUIDropDownMenu(25, 50 + 80, FlxUIDropDownMenu.makeStrIdLabelArray(subMods, true), function(mod:String) {
			var modName = subMods[Std.parseInt(mod)];
			var splitShit = eventModInputText.text.split(":"); // use to get the normal mod

			if (modName == "") {
				eventModInputText.text = splitShit[0]; // remove the sub mod
			} else {
				eventModInputText.text = splitShit[0] + ":" + modName;
			}

			eventModInputText.onTextChange.dispatch("", ""); // make sure it updates
			hasUnsavedChanges = true;
		});
		centerXToObject(eventModInputText, subModDropDown);

		eventDataInputText = new FlxInputText(25, 300, 300, '', 8);
		// eventDataInputText.resize(300, 300);
		eventDataInputText.onTextChange.add((str:String, str2:String) -> {
			var data = getCurrentEventInData();
			if (data != null) {
				try {
					if (data[EVENT_TYPE] == 'ease')
						data[EVENT_DATA][EVENT_EASEDATA] = eventDataInputText.text;
					else
						data[EVENT_DATA][EVENT_SETDATA] = eventDataInputText.text;
					highlightedEvent = data;
					dirtyUpdateEvents = true;
					hasUnsavedChanges = true;
				} catch (_:Dynamic) {}
			}
		});

		var add:FlxButton = new FlxButton(0, selectedEventDataStepper.y + 30, 'Add', function() {
			var data = addNewModData();
			if (data != null) {
				highlightedEvent = data;
				updateSelectedEventDataStepper();
				eventDataInputText.text = findCorrectModData(highlightedEvent) ?? "";
				eventModInputText.text = getEventModData(true);
				eventValueInputText.text = getEventModData(false);
				dirtyUpdateEvents = true;
				hasUnsavedChanges = true;
			}
		});
		var remove:FlxButton = new FlxButton(0, selectedEventDataStepper.y + 50, 'Remove', function() {
			var data = removeModData();
			if (data != null) {
				highlightedEvent = data;
				updateSelectedEventDataStepper();
				eventDataInputText.text = findCorrectModData(highlightedEvent) ?? "";
				eventModInputText.text = getEventModData(true);
				eventValueInputText.text = getEventModData(false);
				dirtyUpdateEvents = true;
				hasUnsavedChanges = true;
			}
		});
		centerXToObject(selectedEventDataStepper, add);
		centerXToObject(selectedEventDataStepper, remove);
		tab_group.add(add);
		tab_group.add(remove);

		textBlockers.push(eventModInputText);
		textBlockers.push(eventDataInputText);
		textBlockers.push(eventValueInputText);
		textBlockers.push(eventEaseInputText);
		textBlockers.push(eventTimeInputText);
		scrollBlockers.push(eventModifierDropDown);
		scrollBlockers.push(eventTypeDropDown);
		scrollBlockers.push(subModDropDown);
		scrollBlockers.push(easeDropDown);

		addUI(tab_group, "addStacked", addStacked, 'Add New Stacked Event', 'Adds a new stacked event and duplicates the current one.');

		addUI(tab_group, "eventDataInputText", eventDataInputText, 'Raw Event Data', 'The raw data used in the event, you wont really need to use this.');
		addUI(tab_group, "stackedEventStepper", stackedEventStepper, 'Stacked Event Stepper', 'Allows you to find/switch to stacked events.');
		tab_group.add(makeLabel(stackedEventStepper, 0, -15, "Stacked Events Index"));

		addUI(tab_group, "eventValueInputText", eventValueInputText, 'Event Value', 'The value that the modifier will change to.');
		addUI(tab_group, "eventModInputText", eventModInputText, 'Event Modifier', 'The name of the modifier used in the event.');

		addUI(tab_group, "repeatBeatGapStepper", repeatBeatGapStepper, 'Repeat Beat Gap', 'The amount of beats in between each repeat.');
		addUI(tab_group, "repeatCheckbox", repeatCheckbox, 'Repeat', 'Check the box if you want the event to repeat.');
		addUI(tab_group, "repeatCountStepper", repeatCountStepper, 'Repeat Count', 'How many times the event will repeat.');
		tab_group.add(makeLabel(repeatBeatGapStepper, 0, -30, "How many beats in between\neach repeat?"));
		tab_group.add(makeLabel(repeatCountStepper, 0, -15, "How many times to repeat?"));

		addUI(tab_group, "eventEaseInputText", eventEaseInputText, 'Event Ease', 'The easing function used by the event (only for "ease" type).');
		addUI(tab_group, "eventTimeInputText", eventTimeInputText, 'Event Ease Time', 'How long the tween takes to finish in beats (only for "ease" type).');
		addUI(tab_group, "eventTimeStepper", eventTimeStepper, 'Event Time', 'The beat the event occurs on.');
		tab_group.add(makeLabel(eventEaseInputText, 0, -15, "Event Ease"));
		tab_group.add(makeLabel(eventTimeInputText, 0, -15, "Event Ease Time (in Beats)"));
		tab_group.add(makeLabel(eventTimeStepper, 0, -15, "Event Beat Time"));
		tab_group.add(makeLabel(eventTypeDropDown, 0, -15, "Event Type"));

		addUI(tab_group, "selectedEventDataStepper", selectedEventDataStepper, 'Selected Event', 'Which modifier event is selected within the event.');
		tab_group.add(makeLabel(selectedEventDataStepper, 0, -15, "Selected Data Index"));
		tab_group.add(makeLabel(eventDataInputText, 0, -15, "Raw Event Data"));
		tab_group.add(makeLabel(eventValueInputText, 0, -15, "Event Value"));
		tab_group.add(makeLabel(eventModInputText, 0, -15, "Event Mod"));
		tab_group.add(makeLabel(subModDropDown, 0, -15, "Sub Mods"));


		addUI(tab_group, "tweenPreview", tweenPreview, 'Ease Preview', 'Graph of the currently selected ease function.');
		addUI(tab_group, "subModDropDown", subModDropDown, 'Sub Mods', 'Drop down for sub mods on the currently selected modifier, not all mods have them.');
		addUI(tab_group, "eventModifierDropDown", eventModifierDropDown, 'Stored Modifiers', 'Drop down for stored modifiers.');
		addUI(tab_group, "eventTypeDropDown", eventTypeDropDown, 'Event Type',
			'Drop down to swtich the event type, currently there is only "set" and "ease", "set" makes the event happen instantly, and "ease" has a time and an ease function to smoothly change the modifiers.');
		addUI(tab_group, "easeDropDown", easeDropDown, 'Eases', 'Drop down that stores all the built-in easing functions.');
		UI_box.addGroup(tab_group);
	}

	public function getCurrentEventInData() // find stored data to match with highlighted event
	{
		if (highlightedEvent == null)
			return null;
		for (i in 0...playfieldRenderer.modchart.data.events.length) {
			if (playfieldRenderer.modchart.data.events[i] == highlightedEvent) {
				return playfieldRenderer.modchart.data.events[i];
			}
		}

		return null;
	}

	public function getMaxEventModDataLength() // used for the stepper so it doesnt go over max and break something
	{
		var data = getCurrentEventInData();
		if (data != null) {
			var dataStr:String = findCorrectModData(data);
			var dataSplit = ModchartUtil.splitArgs(dataStr, false);
			return Math.floor((dataSplit.length / 2) - 1);
		}
		return 0;
	}

	public function updateSelectedEventDataStepper() // update the stepper
	{
		selectedEventDataStepper.max = getMaxEventModDataLength();
		if (selectedEventDataStepper.value > selectedEventDataStepper.max)
			selectedEventDataStepper.value = 0;
	}

	public function updateStackedEventDataStepper() // update the stepper
	{
		stackedEventStepper.max = stackedHighlightedEvents.length - 1;
		stackedEventStepper.value = stackedEventStepper.max; // when you select an event, if theres stacked events it should be the one at the end of the list so just set it to the end
	}

	public inline function getEventModIndex() {
		return Math.floor(selectedEventDataStepper.value);
	}

	public var eventTypes:Array<String> = ["ease", "set"];

	public function onSelectEvent(fromStackedEventStepper = false) {
		// update texts and stuff
		if (highlightedEvent == null)
			return;
		try {
			updateSelectedEventDataStepper();
			updateEventSprites();

			var evType:String = Std.string(highlightedEvent[EVENT_TYPE]);
			var evData:Array<Dynamic> = cast highlightedEvent[EVENT_DATA];
			var isEase = (evType == 'ease');

			eventTypeDropDown.selectedLabel = evType;

			var eventTime:Dynamic = (evData != null && evData.length > EVENT_TIME) ? evData[EVENT_TIME] : 0;
			eventTimeStepper.value = Std.parseFloat(Std.string(eventTime));
			if (Math.isNaN(eventTimeStepper.value))
				eventTimeStepper.value = 0;

			eventEaseInputText.alpha = isEase ? 1 : 0.5;
			eventTimeInputText.alpha = isEase ? 1 : 0.5;

			if (isEase) {
				var easeData:Dynamic = (evData != null && evData.length > EVENT_EASEDATA) ? evData[EVENT_EASEDATA] : "";
				var easeName:Dynamic = (evData != null && evData.length > EVENT_EASE) ? evData[EVENT_EASE] : "linear";
				var easeTime:Dynamic = (evData != null && evData.length > EVENT_EASETIME) ? evData[EVENT_EASETIME] : "1";
				eventDataInputText.text = Std.string(easeData == null ? "" : easeData);
				eventEaseInputText.text = Std.string(easeName == null ? "linear" : easeName);
				eventTimeInputText.text = Std.string(easeTime == null ? "1" : easeTime);
			} else {
				var setData:Dynamic = (evData != null && evData.length > EVENT_SETDATA) ? evData[EVENT_SETDATA] : "";
				eventDataInputText.text = Std.string(setData == null ? "" : setData);
				eventEaseInputText.text = "linear";
				eventTimeInputText.text = "1";
			}

			var modData = getEventModData(true);
			eventModInputText.text = modData;
			eventValueInputText.text = getEventModData(false);

			var modParts = modData.split(":");
			updateSubModList(modParts[0]);
			subModDropDown.selectedLabel = (modParts.length > 1 && subMods.contains(modParts[1])) ? modParts[1] : "";

			if (highlightedEvent[EVENT_REPEAT] != null) {
				repeatBeatGapStepper.value = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBEATGAP];
				repeatCountStepper.value = highlightedEvent[EVENT_REPEAT][EVENT_REPEATCOUNT];
				repeatCheckbox.checked = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBOOL];
			} else {
				repeatBeatGapStepper.value = 0;
				repeatCountStepper.value = 1;
				repeatCheckbox.checked = false;
			}

			if (!fromStackedEventStepper)
				stackedEventStepper.value = 0;
		} catch (_:Dynamic) {}
	}

	public override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>) {
		if (id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper)) {
			var nums:FlxUINumericStepper = cast sender;
			switch (nums.name) {
				case "selectedEventMod":
					if (highlightedEvent != null) {
						eventDataInputText.text = findCorrectModData(highlightedEvent) ?? "";
						eventModInputText.text = getEventModData(true);
						eventValueInputText.text = getEventModData(false);
					}
				case "repeatBeatGap":
					var cur = getCurrentEventInData();
					if (cur != null && cur[EVENT_REPEAT] != null) {
						cur[EVENT_REPEAT][EVENT_REPEATBEATGAP] = repeatBeatGapStepper.value;
						highlightedEvent = cur;
						hasUnsavedChanges = true;
						dirtyUpdateEvents = true;
					}
				case "repeatCount":
					var cur = getCurrentEventInData();
					if (cur != null && cur[EVENT_REPEAT] != null) {
						cur[EVENT_REPEAT][EVENT_REPEATCOUNT] = repeatCountStepper.value;
						highlightedEvent = cur;
						hasUnsavedChanges = true;
						dirtyUpdateEvents = true;
					}
				case "stackedEvent":
					var idx = Std.int(stackedEventStepper.value);
					if (stackedHighlightedEvents != null && idx >= 0 && idx < stackedHighlightedEvents.length) {
						highlightedEvent = stackedHighlightedEvents[idx];
						onSelectEvent(true);
					}
				case "eventTime":
					var cur = getCurrentEventInData();
					if (cur != null && cur[EVENT_DATA] != null) {
						cur[EVENT_DATA][EVENT_TIME] = eventTimeStepper.value;
						highlightedEvent = cur;
						hasUnsavedChanges = true;
						dirtyUpdateEvents = true;
					}
			}
		}
		super.getEvent(id, sender, data, params);
	}

	public var playfieldCountStepper:FlxUINumericStepper;

	@:allow(modcharting.Modifier)
	var check_middlescroll:FlxUICheckBox;

	@:allow(modcharting.ModchartUtil)
	var check_downscroll:FlxUICheckBox;


	public var check_lanePaths:FlxUICheckBox;

	public function setupPlayfieldUI() {
		var tab_group = new FlxUI(null, UI_box);
		tab_group.name = "Playfields";

		playfieldCountStepper = new FlxUINumericStepper(25, 50, 1, 1, 1, 100, 0);
		playfieldCountStepper.value = playfieldRenderer.modchart.data.playfields;

		tab_group.add(playfieldCountStepper);
		tab_group.add(makeLabel(playfieldCountStepper, 0, -15, "Playfield Count"));
		tab_group.add(makeLabel(playfieldCountStepper, 55, 25, "Don't add too many or the game will lag!!!"));
		UI_box.addGroup(tab_group);
	}

	public var sliderRate:FlxUISlider;
	public var songSlider:FlxUISlider;

	public function setupEditorUI() {
		var tab_group = new FlxUI(null, UI_box);
		tab_group.name = "Editor";

		sliderRate = new FlxUISlider(this, 'playbackSpeed', 20, 120, 0.1, 3, 250, null, 5, FlxColor.WHITE, FlxColor.BLACK);
		sliderRate.nameLabel.text = 'Playback Rate';
		sliderRate.callback = function(val:Float) {
			dirtyUpdateEvents = true;
		};

		// `FlxSlider.updateValue()` hands `callback` a 0..1 *ratio*, not the value, and only writes
		// the tracked property when `setVariable` is on. The old callback sidestepped that by ignoring
		// its argument and re-reading `inst.time` after the slider had written it.
		//
		// Two things change here. The slider is bound to `editorPosition` instead of `inst.time`,
		// because FlxSound clamps `inst.time` to `0 .. length - 1` and that is exactly what made the
		// pre roll unreachable. Its floor is therefore `-5` beats rather than 0. And the callback
		// re-derives the absolute time from the ratio, so it stays correct whether or not
		// `setVariable` wrote `editorPosition` for us.
		var minSongTime:Float = -Conductor.crochet * PRE_ROLL_BEATS;
		songSlider = new FlxUISlider(this, 'editorPosition', 20, 200, minSongTime, inst.length, 250, null, 5, FlxColor.WHITE, FlxColor.BLACK);
		songSlider.valueLabel.visible = false;
		songSlider.maxLabel.visible = false;
		songSlider.minLabel.visible = false;
		songSlider.nameLabel.text = 'Song Time';
		songSlider.callback = function(ratio:Float) {
			setPosition((ratio * (inst.length - minSongTime)) + minSongTime);
			dirtyUpdateEvents = true;
			dirtyUpdateNotes = true;
		};

		var check_mute_inst = new FlxUICheckBox(10, 20, null, null, "Mute Instrumental (in editor)", 100);
		check_mute_inst.checked = false;
		check_mute_inst.callback = function() {
			var vol:Float = 1;

			if (check_mute_inst.checked)
				vol = 0;

			inst.volume = vol;
		};
		var check_mute_vocals = new FlxUICheckBox(check_mute_inst.x + 120, check_mute_inst.y, null, null, "Mute Main Vocals (in editor)", 100);
		check_mute_vocals.checked = false;
		check_mute_vocals.callback = function() {
			var vol:Float = 1;
			if (check_mute_vocals.checked)
				vol = 0;

			if (vocals != null)
				vocals.volume = vol;
		};
		#if (PSYCH && PSYCHVERSION >= "0.7.3")
		var check_mute_opponent_vocals = new FlxUICheckBox(check_mute_inst.x + 120, check_mute_inst.y + 40, null, null, "Mute Opp. Vocals (in editor)", 100);
		check_mute_opponent_vocals.checked = false;
		check_mute_opponent_vocals.callback = function() {
			var vol:Float = 1;
			if (check_mute_opponent_vocals.checked)
				vol = 0;

			if (opponentVocals != null)
				opponentVocals.volume = vol;
		};
		#end

		check_middlescroll = new FlxUICheckBox(check_mute_inst.x, check_mute_inst.y + 25, null, null, "Toggle Middlescroll (In Editor)", 100);
		check_middlescroll.checked = Options.getData("middlescroll");
		check_middlescroll.callback = function() {
			playerStrums.clear();
			opponentStrums.clear();
			strumLineNotes.clear();
			if (check_middlescroll.checked) {
				generateStaticArrows(50, false);
				generateStaticArrows(0.5, true);
			} else {
				generateStaticArrows(0, false);
				generateStaticArrows(1, true);
			}
			NoteMovement.getDefaultStrumPosEditor(this);
			if (playfieldRenderer != null) {
				playfieldRenderer.modifierTable.reconstructTable();
				regenerateLanePaths();
			}
		};

		check_downscroll = new FlxUICheckBox(check_mute_vocals.x, check_middlescroll.y, null, null, "Toggle Downscroll (In Editor)", 100);
		check_downscroll.checked = Options.getData("downscroll");
		check_downscroll.callback = function() {
			#if (PSYCH)
			strumLine = new FlxSprite(#if !(PSYCHVERSION >= "0.7") ClientPrefs.middleScroll #else ClientPrefs.data.middleScroll #end
				?PlayState.STRUM_X_MIDDLESCROLL:PlayState.STRUM_X, 50).makeGraphic(FlxG.width, 10);
			if (ModchartUtil.getDownscroll(this))
				strumLine.y = FlxG.height - 150;
			#else
			strumLine = new FlxSprite(0, 100).makeGraphic(FlxG.width, 10);
			#if LEATHER
			if (ModchartUtil.getDownscroll(this))
				strumLine.y = FlxG.height - 100;
			#end
			#end
			playerStrums.clear();
			opponentStrums.clear();
			strumLineNotes.clear();
			for (note in notes.members) {
				if (note.isSustainNote)
					note.flipY = check_downscroll.checked;
			}
			for (note in unspawnNotes) {
				if (note.isSustainNote)
					note.flipY = check_downscroll.checked;
			}
			if (check_middlescroll.checked) {
				generateStaticArrows(50, false);
				generateStaticArrows(0.5, true);
			} else {
				generateStaticArrows(0, false);
				generateStaticArrows(1, true);
			}
			NoteMovement.getDefaultStrumPosEditor(this);
			if (playfieldRenderer != null) {
				playfieldRenderer.modifierTable.reconstructTable();
				regenerateLanePaths();
			}
		};

		check_lanePaths = new FlxUICheckBox(
			check_middlescroll.x,
			check_middlescroll.y + 50,
			null,
			null,
			"Show Lane Paths",
			100
		);

		check_lanePaths.checked = false;

		check_lanePaths.callback = function()
		{
			if (playfieldRenderer != null)
			{
				for (path in playfieldRenderer.lanePaths)
				{
					path.visible = check_lanePaths.checked;
					path.active = check_lanePaths.checked;
				}
			}
		};

		#if LEATHER
		check_previewStage = new FlxUICheckBox(check_lanePaths.x, check_lanePaths.y + 25, null, null, "Show Bg & Characters (Preview)", 100);
		check_previewStage.checked = false;
		check_previewStage.callback = function() {
			if (check_previewStage.checked) {
				buildStagePreview();
				if (camStagePreview != null) {
					camStagePreview.visible = true;
					if (FlxG.cameras.list.contains(camStagePreview)) {
						FlxG.cameras.remove(camStagePreview, false);
						FlxG.cameras.insert(camStagePreview, 0, false);
					}
					if (FlxG.game != null && camStagePreview.flashSprite != null && camGame.flashSprite != null) {
						var gameIdx:Int = FlxG.game.getChildIndex(camGame.flashSprite);
						FlxG.game.addChildAt(camStagePreview.flashSprite, gameIdx > 0 ? (gameIdx - 1) : 0);
					}
				}
				if (editorBG != null) editorBG.visible = false;
				camGame.bgColor = FlxColor.TRANSPARENT; // let the backmost preview camera show through
				if (grid != null) grid.alpha = 0.6;
			} else {
				hideStagePreview();
				if (camStagePreview != null) camStagePreview.visible = false;
				if (editorBG != null) editorBG.visible = true;
				camGame.bgColor = FlxColor.BLACK;
				if (grid != null) grid.alpha = 1.0;
			}
			FlxG.camera = camGame;
		};
		#end

		var resetSpeed:FlxButton = new FlxButton(sliderRate.x + 300, sliderRate.y, 'Reset', function() {
			playbackSpeed = 1.0;
		});

		var saveJsonAs:FlxUIButton = new FlxUIButton(20, 300, 'Save Modchart As', function() {
			saveasModchartJson(this);
		});
		addUI(tab_group, "saveJson", saveJsonAs, 'Save Modchart As', 'Saves the modchart to a .json file which can be stored and loaded later.');

		var saveJson:FlxUIButton = new FlxUIButton(saveJsonAs.x + 125,saveJsonAs.y,'Save Modchart',function()
		{
			saveModchartJson(this);
		});
		addUI(tab_group, "saveJson", saveJson, 'Save Modchart', 'Saves the modchart to a .json file which can be stored and loaded later.');
		 check_diff_modchart = new FlxUICheckBox(saveJson.x + 100,saveJson.y,null,null,"Save per difficulty",120);
		tab_group.add(check_diff_modchart);

		check_autoSave = new FlxUICheckBox(check_diff_modchart.x, check_diff_modchart.y + 25, null, null, "Auto-Save (5 min)", 120);
		check_autoSave.checked = true;
		tab_group.add(check_autoSave);

		tab_group.add(sliderRate);
		addUI(tab_group, "resetSpeed", resetSpeed, 'Reset Speed', 'Resets playback speed to 1.');
		tab_group.add(songSlider);

		tab_group.add(check_mute_inst);
		tab_group.add(check_mute_vocals);

		tab_group.add(check_middlescroll);
		tab_group.add(check_lanePaths);
		tab_group.add(check_downscroll);
		#if LEATHER tab_group.add(check_previewStage); #end
		#if (PSYCH && PSYCHVERSION >= "0.7.3") tab_group.add(check_mute_opponent_vocals); #end

		UI_box.addGroup(tab_group);
	}

	#if LEATHER
	function updateStagePreviewSing():Void {
		if (notes == null) return;
		var singAnims:Array<String> = ["singLEFT", "singDOWN", "singUP", "singRIGHT"];
		for (note in notes.members) {
			if (note == null || !note.alive || !note.exists || !note.shouldHit) continue;
			if (note.isSustainNote) {
				if (Conductor.songPosition >= note.strumTime) {
					var anim:String = singAnims[note.noteData % singAnims.length];
					var char:Character = note.mustPress ? previewCharP1 : previewCharP2;
					if (char != null) {
						var isSinging:Bool = char.animation.curAnim != null && char.animation.curAnim.name.startsWith(anim);
						if (!isSinging && char.isCharacterGroup && char.otherCharacters != null) {
							for (c in char.otherCharacters)
								if (c != null && c.animation.curAnim != null && c.animation.curAnim.name.startsWith(anim)) isSinging = true;
						}
						if (isSinging) {
							char.holdTimer = 0;
							if (char.isCharacterGroup && char.otherCharacters != null)
								for (c in char.otherCharacters) if (c != null) c.holdTimer = 0;
						}
					}
				}
				continue;
			}
			var key:String = (note.mustPress ? "p1:" : "p2:") + note.noteData + ":" + note.strumTime;
			if (previewSung.exists(key)) continue;
			// only latch AFTER the note actually crosses, else it'd be marked as
			// sung the very first frame it spawns (2000ms early) and never animate.
			if (Conductor.songPosition < note.strumTime) continue;
			if (Conductor.songPosition - note.strumTime > 350) {
				previewSung.set(key, true);
				continue;
			}
			previewSung.set(key, true);
			var singAnim:String = singAnims[note.noteData % singAnims.length];
			if (note.mustPress) {
				if (previewCharP1 != null) playAnimOnNotePreview(previewCharP1, note, singAnim);
			} else {
				if (previewCharP2 != null) playAnimOnNotePreview(previewCharP2, note, singAnim);
			}
		}
	}

	function playAnimOnNotePreview(char:Character, note:game.Note, singAnim:String):Void {
		if (char == null) return;
		var animToPlay:String = singAnim;
		if (note != null) {
			if (note.singAnimSuffix != null && note.singAnimSuffix != "" && char.hasAnim(singAnim + note.singAnimSuffix)) {
				animToPlay = singAnim + note.singAnimSuffix;
			}
			if (note.singAnimPrefix != null && note.singAnimPrefix != "sing" && note.singAnimPrefix != "") {
				var prefixAnim:String = animToPlay.replace("sing", note.singAnimPrefix);
				if (char.hasAnim(prefixAnim)) animToPlay = prefixAnim;
			}
		}

		char.playAnim(animToPlay, true);
		char.holdTimer = 0;

		if (char.isCharacterGroup && char.otherCharacters != null) {
			var chars:Array<Int> = (note != null && note.characters != null) ? note.characters : [];
			var charID:Int = note != null ? note.character : char.mainCharacterID;
			var targets:Array<Int> = (chars.length <= 1) ? [charID] : chars;
			for (i in targets) {
				if (i < char.otherCharacters.length) {
					var c = char.otherCharacters[i];
					if (c != null) {
						char.activeCharacterID = i;
						var cAnim:String = animToPlay;
						if (!c.hasAnim(cAnim)) cAnim = singAnim;
						c.playAnim(cAnim, true);
						c.holdTimer = 0;
					}
				}
			}
		}
	}

	function danceCharPreview(char:Character, elapsed:Float):Void {
		if (char == null) return;
		var holdLimit:Float = (char.singDuration > 0 ? char.singDuration : 4) * (Conductor.stepCrochet * 0.001);
		if (holdLimit < 0.2) holdLimit = 0.2;

		if (char.isCharacterGroup && char.otherCharacters != null) {
			for (c in char.otherCharacters) {
				if (c != null) {
					var cLimit:Float = (c.singDuration > 0 ? c.singDuration : 4) * (Conductor.stepCrochet * 0.001);
					if (cLimit < 0.2) cLimit = 0.2;
					if (c.animation.curAnim != null && c.animation.curAnim.name.startsWith("sing")) {
						c.holdTimer += elapsed;
						if (c.holdTimer >= cLimit) {
							c.dance();
							c.holdTimer = 0;
						}
					} else if (c.animation.curAnim == null || c.animation.curAnim.finished) {
						c.dance();
					}
				}
			}
		}

		if (char.animation.curAnim != null && char.animation.curAnim.name.startsWith("sing")) {
			char.holdTimer += elapsed;
			if (char.holdTimer >= holdLimit) {
				char.dance();
				char.holdTimer = 0;
			}
		} else if (char.animation.curAnim == null || char.animation.curAnim.finished) {
			char.dance();
		}
	}

	function buildStagePreview():Void {
		var SONG = PlayState.SONG;

		if (previewStageGroup == null) {
			var stgName:String = (SONG != null && SONG.stage != null && SONG.stage != '') ? SONG.stage : 'stage';
			previewStageGroup = new game.StageGroup();
			previewStageGroup.stage = stgName;
			try { previewStageGroup.updateStage(stgName); } catch (e:Dynamic) {}
		}

		if (previewCharP1 == null && previewCharP2 == null && previewCharGF == null) {
			var p1:String = (SONG != null && SONG.player1 != null && SONG.player1 != '') ? SONG.player1 : 'bf';
			var p2:String = (SONG != null && SONG.player2 != null && SONG.player2 != '') ? SONG.player2 : 'dad';
			var gf:String = 'gf';
			if (SONG != null) {
				if (SONG.gf != null && SONG.gf != '') gf = SONG.gf;
				else if (SONG.gfVersion != null && SONG.gfVersion != '') gf = SONG.gfVersion;
				else if (SONG.player3 != null && SONG.player3 != '') gf = SONG.player3;
			}
			try {
				previewCharGF = new game.Character(400, 130, gf, false);
				previewCharP2 = new game.Character(100, 100, p2, false);
				previewCharP1 = new game.Character(770, 450, p1, true);
			} catch (e:Dynamic) {}
		}

		// re-z order every build: stage -> gf -> dad -> bf -> infrontOfGF -> foreground
		remove(previewStageGroup);
		if (previewStageGroup != null && previewStageGroup.foregroundSprites != null) remove(previewStageGroup.foregroundSprites);
		if (previewStageGroup != null && previewStageGroup.infrontOfGFSprites != null) remove(previewStageGroup.infrontOfGFSprites);
		remove(previewCharGF);
		remove(previewCharP2);
		remove(previewCharP1);

		if (previewStageGroup != null) {
			previewStageGroup.visible = true;
			if (previewStageGroup.foregroundSprites != null) previewStageGroup.foregroundSprites.visible = true;
			if (previewStageGroup.infrontOfGFSprites != null) previewStageGroup.infrontOfGFSprites.visible = true;
		}

		var insertIdx:Int = editorBG != null ? (members.indexOf(editorBG) + 1) : 0;
		if (insertIdx < 0) insertIdx = 0;
		insert(insertIdx, previewStageGroup);
		var curIdx:Int = members.indexOf(previewStageGroup) + 1;
		if (previewCharGF != null) { setCharGroupVisible(previewCharGF, true); insertCharGroup(previewCharGF, curIdx); curIdx += charGroupCount(previewCharGF); }
		if (previewCharP2 != null) { setCharGroupVisible(previewCharP2, true); insertCharGroup(previewCharP2, curIdx); curIdx += charGroupCount(previewCharP2); }
		if (previewCharP1 != null) { setCharGroupVisible(previewCharP1, true); insertCharGroup(previewCharP1, curIdx); curIdx += charGroupCount(previewCharP1); }
		if (previewStageGroup != null && previewStageGroup.infrontOfGFSprites != null) insert(curIdx, previewStageGroup.infrontOfGFSprites);
		if (previewStageGroup != null && previewStageGroup.foregroundSprites != null) insert(curIdx, previewStageGroup.foregroundSprites);

		if (previewStageGroup != null && previewCharP1 != null && previewCharP2 != null && previewCharGF != null)
			previewStageGroup.setCharOffsets(previewCharP1, previewCharGF, previewCharP2);

		if (previewStageGroup != null) {
			setCamerasRecursive(previewStageGroup, camStagePreview);
			if (previewStageGroup.foregroundSprites != null) setCamerasRecursive(previewStageGroup.foregroundSprites, camStagePreview);
			if (previewStageGroup.infrontOfGFSprites != null) setCamerasRecursive(previewStageGroup.infrontOfGFSprites, camStagePreview);
		}
		setCharGroupCamera(previewCharGF, camStagePreview);
		setCharGroupCamera(previewCharP2, camStagePreview);
		setCharGroupCamera(previewCharP1, camStagePreview);
		// static center focus: midpoint between P1 & P2 + stage zoom (no follow, no cam events)
		if (camStagePreview != null && previewCharP1 != null && previewCharP2 != null) {
			var p1Mid:FlxPoint = previewCharP1.getMidpoint();
			var p2Mid:FlxPoint = previewCharP2.getMidpoint();
			var midX:Float = (p1Mid.x + p2Mid.x) / 2;
			var midY:Float = (p1Mid.y + p2Mid.y) / 2;
			p1Mid.put();
			p2Mid.put();
			camStagePreview.focusOn(new FlxPoint(midX, midY));
			camStagePreview.zoom = (previewStageGroup != null && previewStageGroup.camZoom > 0) ? previewStageGroup.camZoom : 1.0;
		}
	}

	function hideStagePreview():Void {
		previewSung.clear();
		if (previewStageGroup != null) previewStageGroup.visible = false;
		setCharGroupVisible(previewCharGF, false);
		setCharGroupVisible(previewCharP2, false);
		setCharGroupVisible(previewCharP1, false);
	}

	function insertCharGroup(char:Character, index:Int):Void {
		if (char == null) return;
		insert(index, char);
		if (char.isCharacterGroup && char.otherCharacters != null) {
			var i:Int = index + 1;
			for (c in char.otherCharacters) {
				if (c != null) { insert(i, c); i++; }
			}
		}
	}

	function charGroupCount(char:Character):Int {
		if (char == null) return 0;
		var n:Int = 1;
		if (char.isCharacterGroup && char.otherCharacters != null) n += char.otherCharacters.length;
		return n;
	}

	function setCharGroupVisible(char:Character, vis:Bool):Void {
		if (char == null) return;
		char.visible = vis;
		if (char.isCharacterGroup && char.otherCharacters != null) {
			for (c in char.otherCharacters) if (c != null) c.visible = vis;
		}
	}

	function setCharGroupCamera(char:Character, cam:FlxCamera):Void {
		if (char == null) return;
		char.cameras = [cam];
		if (char.isCharacterGroup && char.otherCharacters != null) {
			for (c in char.otherCharacters) if (c != null) c.cameras = [cam];
		}
	}

	function setCamerasRecursive(group:Dynamic, cam:FlxCamera):Void {
		if (group == null) return;
		var members:Array<Dynamic> = cast group.members;
		if (members == null) return;
		for (m in members) {
			if (m == null) continue;
			if (Std.isOfType(m, FlxObject))
				(cast m : FlxObject).cameras = [cam];
			if (Reflect.hasField(m, 'members') && Std.isOfType(Reflect.field(m, 'members'), Array))
				setCamerasRecursive(m, cam);
		}
	}

	function destroyStagePreview():Void {
		if (previewStageGroup != null) { remove(previewStageGroup); previewStageGroup.destroy(); previewStageGroup = null; }
		if (previewCharGF != null) { destroyPreviewChar(previewCharGF); previewCharGF = null; }
		if (previewCharP2 != null) { destroyPreviewChar(previewCharP2); previewCharP2 = null; }
		if (previewCharP1 != null) { destroyPreviewChar(previewCharP1); previewCharP1 = null; }
	}

	function destroyPreviewChar(char:Character):Void {
		if (char == null) return;
		remove(char);
		if (char.isCharacterGroup && char.otherCharacters != null) {
			for (c in char.otherCharacters) { if (c != null) { remove(c); c.destroy(); } }
		}
		char.destroy();
	}
	#end

	public function addUI(tab_group:FlxUI, name:String, ui:FlxSprite, title:String = "", body:String = "", anchor:Anchor = null) {
		try {
			var targetUI:FlxSprite = ui;
			if (Std.isOfType(ui, FlxUIDropDownMenu)) {
				var drop:FlxUIDropDownMenu = cast ui;
				if (drop.header != null && drop.header.button != null)
					targetUI = drop.header.button;
			}
			if (tooltips != null && targetUI != null) {
				tooltips.add(targetUI, {
					title: title,
					body: body,
					anchor: anchor,
					style: {
						titleWidth: 150,
						bodyWidth: 150,
						bodyOffset: FlxPoint.get(5, 5),
						leftPadding: 5,
						rightPadding: 5,
						topPadding: 5,
						bottomPadding: 5,
						borderSize: 1,
					}
				});
			}
		} catch (_:Dynamic) {
		}

		tab_group.add(ui);
	}

	public inline function centerXToObject(obj1:FlxSprite, obj2:FlxSprite) // snap second obj to first
	{
		obj2.x = obj1.x + (obj1.width / 2) - (obj2.width / 2);
	}

	public function makeLabel(obj:FlxSprite, offsetX:Float, offsetY:Float, textStr:String) {
		var text = new FlxText(0, obj.y + offsetY, 0, textStr);
		centerXToObject(obj, text);
		text.x += offsetX;
		return text;
	}

	public var _file:FileReference;

	public function saveasModchartJson(?instance:ModchartMusicBeatState = null):Void {
		if (instance == null)
			instance = PlayState.instance;

		var data:String = Json.stringify(instance.playfieldRenderer.modchart.data, "\t");
		// data = data.replace("\n", "");
		// data = data.replace(" ", "");
		#if sys
		// sys.io.File.saveContent("modchart.json", data.trim());
		if ((data != null) && (data.length > 0)) {
			_file = new FileReference();
			_file.addEventListener(#if desktop openfl.events.Event.SELECT #else openfl.events.Event.COMPLETE #end, onSaveComplete);
			_file.addEventListener(openfl.events.Event.CANCEL, onSaveCancel);
			_file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_file.save(data.trim(), "modchart.json");
		}
		#end

		hasUnsavedChanges = false;
	}

	public function saveModchartJson(?instance:ModchartMusicBeatState = null):Void
	{
		if (instance == null)
			instance = PlayState.instance;

		#if sys
		var song:String = PlayState.SONG.song.toLowerCase();
		var curMod:String = Options.getData("curMod");

		var folder:String = 'mods/$curMod/data/song data/$song/';

		if (!FileSystem.exists(folder))
			FileSystem.createDirectory(folder);

		var filename:String = "modchart.json";

		if (check_diff_modchart.checked)
		{
			var diff:String = PlayState.storyDifficultyStr.toLowerCase();
			filename = 'modchart-$diff.json';
		}

		var songpath:String = folder + filename;

		var data:String = Json.stringify(instance.playfieldRenderer.modchart.data, "\t").trim();

		if (data != null && data.length > 0)
		{
			File.saveContent(songpath, data);
			PlayState.SONG.modchartingTools = true;
			trace("Saved: " + songpath);
			hasUnsavedChanges = false;
		}
		#end
	}
	function onSaveComplete(_):Void {
		_file.removeEventListener(#if desktop openfl.events.Event.SELECT #else openfl.events.Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(openfl.events.Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	/**
	 * Called when the save file dialog is cancelled.
	 */
	function onSaveCancel(_):Void {
		_file.removeEventListener(#if desktop openfl.events.Event.SELECT #else openfl.events.Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(openfl.events.Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	/**
	 * Called if there is an error while saving the gameplay recording.
	 */
	function onSaveError(_):Void {
		_file.removeEventListener(#if desktop openfl.events.Event.SELECT #else openfl.events.Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(openfl.events.Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	function showAutoSaveNotification() {
		var text = new FlxText(0, UI_box.y + UI_box.height + 20, FlxG.width, "Modchart Auto-Saved!", 32);
		text.alignment = CENTER;
		text.color = FlxColor.LIME;
		text.borderStyle = FlxTextBorderStyle.OUTLINE;
		text.borderColor = FlxColor.BLACK;
		text.borderSize = 2;
		text.scrollFactor.set();
		add(text);

		FlxTween.tween(text, {alpha: 0, y: text.y - 40}, 2, {
			ease: FlxEase.quadOut,
			onComplete: function(_) {
				text.destroy();
			}
		});
	}
}

class ModchartEditorHelpSubstate extends MusicBeatSubstate {
	var pages:Array<{title:String, body:String}> = [];
	var pageIndex:Int = 0;
	var titleText:FlxText;
	var sectionText:FlxText;
	var bodyText:FlxText;
	var pageText:FlxText;
	var prevBtn:FlxUIButton;
	var nextBtn:FlxUIButton;
	var diagramGroup:FlxTypedGroup<FlxObject>;
	var pageDots:Array<FlxSprite> = [];

	static inline final DIAG_X:Float = 665;
	static inline final DIAG_Y:Float = 148;
	static inline final DIAG_W:Int = 500;
	static inline final DIAG_H:Int = 340;

	override public function create() {
		super.create();

		pages = [
			{
				title: "Welcome",
				body: "Welcome to the Modchart Editor.\n\nCreate and preview modcharts (events and modifiers) directly on top of your song.\n\nWorkflow:\n  1. Add and configure Modifiers\n  2. Place 'set' or 'ease' Events on the grid\n  3. Save your modchart as JSON\n\nClick Next for a quick step-by-step guide."
			},
			{
				title: "1) Basic Controls",
				body: "- Song Time bar: scrub through the song position.\n- Playback Rate: slow down or speed up playback.\n- Mute Inst / Vocals: toggle audio tracks.\n- Show/Hide Notes: toggle notes and strums.\n- Show/Hide UI: toggle editor panels.\n- Help button: open this guide anytime."
			},
			{
				title: "2) Creating & Selecting Events",
				body: "- Open the Events tab and click an empty grid cell to create a new event.\n- If an event is already selected, the new one copies its data for quick duplication.\n- Click an existing event to select it.\n- Multiple events on the same spot are stacked.\n- Press Backspace to delete the selected event."
			},
			{
				title: "3) Editing Events",
				body: "- Event Type:\n    * 'set' changes the value instantly.\n    * 'ease' transitions smoothly over time.\n- Value / Mod: choose the target modifier and value.\n- Ease / Ease Time: used only by 'ease' events.\n- Repeat: repeat the event every N beats.\n- Stacked Events: cycle between overlapping events."
			},
			{
				title: "4) Modifiers, Playfields & Saving",
				body: "- Modifiers tab: add, select, and configure modifier name, class, type, playfield, and lane.\n- Playfields tab: adjust how many playfields exist.\n- Save / Save As: export your modchart to JSON.\n- Auto-Save: saves periodically when enabled.\n- On exit, you will be prompted if changes are unsaved."
			}
		];

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0;
		bg.scrollFactor.set();
		add(bg);
		FlxTween.tween(bg, {alpha: 0.72}, 0.3, {ease: FlxEase.quartInOut});

		var cardBorder:FlxSprite = makeBox(68, 38, FlxG.width - 136, FlxG.height - 92, 0xFF3A4660);
		add(cardBorder);
		var cardBg:FlxSprite = makeBox(70, 40, FlxG.width - 140, FlxG.height - 96, 0xFF151924);
		add(cardBg);

		titleText = new FlxText(0, 56, FlxG.width - 160, "Modchart Editor Guide", 34);
		titleText.setFormat(null, 34, 0xFFFFFFFF, CENTER);
		titleText.screenCenter(X);
		titleText.scrollFactor.set();
		add(titleText);

		sectionText = new FlxText(106, 108, 530, "", 24);
		sectionText.setFormat(null, 24, 0xFF56CCF2, LEFT);
		sectionText.scrollFactor.set();
		add(sectionText);

		bodyText = new FlxText(106, 152, 530, "", 20);
		bodyText.setFormat(null, 20, 0xFFE2E8F0, LEFT);
		bodyText.scrollFactor.set();
		add(bodyText);

		var diagBorder:FlxSprite = makeBox(DIAG_X - 2, DIAG_Y - 2, DIAG_W + 4, DIAG_H + 4, 0xFF2D3748);
		add(diagBorder);
		var diagBg:FlxSprite = makeBox(DIAG_X, DIAG_Y, DIAG_W, DIAG_H, 0xFF0D111A);
		add(diagBg);

		diagramGroup = new FlxTypedGroup<FlxObject>();
		add(diagramGroup);

		var dotsTotalWidth:Float = (pages.length * 16) + ((pages.length - 1) * 10);
		var dotStartX:Float = (FlxG.width - dotsTotalWidth) * 0.5;
		for (i in 0...pages.length) {
			var dot:FlxSprite = makeBox(dotStartX + i * 26, 514, 16, 8, FlxColor.WHITE);
			dot.color = 0xFF475569;
			add(dot);
			pageDots.push(dot);
		}

		pageText = new FlxText(0, 528, FlxG.width, "", 16);
		pageText.setFormat(null, 16, 0xFF94A3B8, CENTER);
		pageText.scrollFactor.set();
		add(pageText);

		prevBtn = makeNavButton('Previous', (FlxG.width * 0.25), function() {
			if (pageIndex > 0) {
				pageIndex--;
				updatePage();
			}
		});
		add(prevBtn);

		nextBtn = makeNavButton('Next', (FlxG.width * 0.5), function() {
			if (pageIndex < pages.length - 1) {
				pageIndex++;
				updatePage();
			}
		});
		add(nextBtn);

		var closeBtn:FlxUIButton = makeNavButton('Close', (FlxG.width * 0.75), function() {
			close();
		});
		add(closeBtn);

		updatePage();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
	}

	function makeNavButton(label:String, centerX:Float, onClick:Void->Void):FlxUIButton {
		var btn:FlxUIButton = new FlxUIButton(0, 578, label, onClick);
		btn.scale.set(2.2, 2.2);
		btn.updateHitbox();
		btn.label.size = 11;
		btn.autoCenterLabel();
		btn.x = centerX - (btn.width * 0.5);
		btn.scrollFactor.set();
		return btn;
	}

	function makeBox(x:Float, y:Float, w:Int, h:Int, color:Int):FlxSprite {
		var s:FlxSprite = new FlxSprite(x, y).makeGraphic(w, h, color, true);
		s.scrollFactor.set();
		return s;
	}

	function addDiagBox(rx:Float, ry:Float, w:Int, h:Int, fillColor:Int, ?borderColor:Int):FlxSprite {
		if (borderColor != null) {
			var b = makeBox(DIAG_X + rx - 2, DIAG_Y + ry - 2, w + 4, h + 4, borderColor);
			diagramGroup.add(b);
		}
		var s = makeBox(DIAG_X + rx, DIAG_Y + ry, w, h, fillColor);
		diagramGroup.add(s);
		return s;
	}

	function addDiagText(rx:Float, ry:Float, w:Float, text:String, size:Int, color:Int, align:FlxTextAlign = CENTER):FlxText {
		var t = new FlxText(DIAG_X + rx, DIAG_Y + ry, w, text, size);
		t.setFormat(null, size, color, align);
		t.scrollFactor.set();
		diagramGroup.add(t);
		return t;
	}

	function updatePage() {
		sectionText.text = pages[pageIndex].title;
		bodyText.text = pages[pageIndex].body;
		pageText.text = 'Page ' + (pageIndex + 1) + ' / ' + pages.length;
		prevBtn.alpha = pageIndex > 0 ? 1 : 0.45;
		nextBtn.alpha = pageIndex < pages.length - 1 ? 1 : 0.45;

		for (i in 0...pageDots.length) {
			pageDots[i].color = (i == pageIndex) ? 0xFF56CCF2 : 0xFF475569;
		}

		diagramGroup.forEach(function(obj:FlxObject) {
			if (obj != null)
				obj.destroy();
		});
		diagramGroup.clear();

		switch (pageIndex) {
			case 0: buildOverviewDiagram();
			case 1: buildControlsDiagram();
			case 2: buildEventsGridDiagram();
			case 3: buildSetVsEaseDiagram();
			case 4: buildPlayfieldsSaveDiagram();
		}
	}

	function buildOverviewDiagram() {
		addDiagText(0, 20, DIAG_W, "MODCHART WORKFLOW", 16, 0xFF94A3B8);

		var labels = ["1. Modifiers", "2. Events", "3. Save JSON"];
		var subs = ["Define effect\n& target lane", "Place 'set' or\n'ease' on grid", "Export file\nfor PlayState"];
		var colors = [0xFF2F80ED, 0xFFF2994A, 0xFF27AE60];
		for (i in 0...3) {
			var bx:Float = 24 + i * 162;
			addDiagBox(bx, 74, 128, 92, 0xFF1E293B, colors[i]);
			addDiagBox(bx, 74, 128, 26, colors[i]);
			addDiagText(bx, 79, 128, labels[i], 13, 0xFFFFFFFF);
			addDiagText(bx + 6, 114, 116, subs[i], 13, 0xFFCBD5E1);
			if (i < 2) {
				addDiagBox(bx + 134, 118, 22, 4, 0xFF94A3B8);
				addDiagText(bx + 136, 107, 24, ">", 20, 0xFFFFFFFF);
			}
		}

		addDiagBox(28, 210, 444, 96, 0xFF161D2E, 0xFF334155);
		addDiagText(38, 220, 424, "Live Preview", 14, 0xFF56CCF2, LEFT);
		var laneColors = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];
		for (l in 0...4) {
			var lx:Float = 112 + l * 74;
			addDiagBox(lx, 246, 46, 46, 0xFF0F172A, laneColors[l]);
			addDiagBox(lx + 10, 256, 26, 26, laneColors[l]);
		}
	}

	function buildControlsDiagram() {
		addDiagText(0, 18, DIAG_W, "EDITOR CONTROLS MAP", 16, 0xFF94A3B8);

		addDiagBox(26, 60, 448, 228, 0xFF161D2E, 0xFF334155);
		addDiagText(38, 70, 200, "Song Time", 14, 0xFFE2E8F0, LEFT);
		addDiagBox(38, 96, 424, 14, 0xFF334155);
		addDiagBox(38, 96, 195, 14, 0xFF56CCF2);
		addDiagBox(229, 89, 8, 28, 0xFFFFFFFF);

		addDiagBox(38, 134, 132, 54, 0xFF1E293B, 0xFF475569);
		addDiagText(42, 142, 124, "Playback Rate", 12, 0xFF94A3B8);
		addDiagText(42, 162, 124, "1.0x", 15, 0xFFFFFFFF);

		addDiagBox(184, 134, 132, 54, 0xFF1E293B, 0xFF475569);
		addDiagText(188, 142, 124, "Audio Mute", 12, 0xFF94A3B8);
		addDiagText(188, 162, 124, "Inst / Vocals", 13, 0xFFFFFFFF);

		addDiagBox(330, 134, 132, 54, 0xFF1E293B, 0xFF475569);
		addDiagText(334, 142, 124, "Visibility", 12, 0xFF94A3B8);
		addDiagText(334, 162, 124, "Notes / UI", 13, 0xFFFFFFFF);

		addDiagBox(330, 212, 132, 46, 0xFF0E7490, 0xFF56CCF2);
		addDiagText(330, 226, 132, "Help", 16, 0xFFFFFFFF);
		addDiagBox(38, 224, 278, 22, 0xFF0D111A);
		addDiagText(42, 226, 270, "Click Help anytime to reopen ->", 13, 0xFF56CCF2, RIGHT);

		addDiagText(26, 300, 448, "Tip: Scrub the Song Time bar to inspect any beat.", 13, 0xFF94A3B8);
	}

	function buildEventsGridDiagram() {
		addDiagText(0, 18, DIAG_W, "EVENTS GRID & STACKING", 16, 0xFF94A3B8);

		var gx:Float = 46;
		var gy:Float = 60;
		var cellW:Int = 66;
		var cellH:Int = 48;
		for (row in 0...4) {
			for (col in 0...4) {
				var fill = ((row + col) % 2 == 0) ? 0xFF1A2234 : 0xFF141B2A;
				addDiagBox(gx + col * cellW, gy + row * cellH, cellW - 2, cellH - 2, fill, 0xFF28344D);
			}
		}

		// Selected event
		addDiagBox(gx + 1 * cellW + 8, gy + 1 * cellH + 8, cellW - 18, cellH - 18, 0xFF2F80ED, 0xFF56CCF2);
		addDiagText(gx + 1 * cellW, gy + 1 * cellH + 16, cellW - 2, "SEL", 12, 0xFFFFFFFF);

		// Copy arrow to empty cell
		addDiagBox(gx + 2 * cellW - 6, gy + 1 * cellH + 22, 16, 4, 0xFF56CCF2);
		addDiagBox(gx + 2 * cellW + 8, gy + 1 * cellH + 8, cellW - 18, cellH - 18, 0xFF1E3A5F, 0xFF56CCF2);
		addDiagText(gx + 2 * cellW, gy + 1 * cellH + 16, cellW - 2, "NEW", 12, 0xFF56CCF2);

		// Stacked events
		addDiagBox(gx + 0 * cellW + 14, gy + 3 * cellH + 4, cellW - 22, cellH - 18, 0xFF8B5CF6);
		addDiagBox(gx + 0 * cellW + 10, gy + 3 * cellH + 8, cellW - 22, cellH - 18, 0xFFF2994A);
		addDiagBox(gx + 0 * cellW + 6, gy + 3 * cellH + 12, cellW - 22, cellH - 18, 0xFF27AE60, 0xFFFFFFFF);
		addDiagText(gx + 0 * cellW + 6, gy + 3 * cellH + 16, cellW - 22, "x3", 12, 0xFFFFFFFF);

		// Legend on right
		addDiagBox(332, 68, 18, 18, 0xFF2F80ED, 0xFF56CCF2);
		addDiagText(358, 68, 128, "Selected event", 13, 0xFFE2E8F0, LEFT);
		addDiagBox(332, 108, 18, 18, 0xFF1E3A5F, 0xFF56CCF2);
		addDiagText(358, 108, 128, "Click = copy", 13, 0xFFE2E8F0, LEFT);
		addDiagBox(332, 148, 18, 18, 0xFF27AE60, 0xFFFFFFFF);
		addDiagText(358, 148, 128, "Stacked events", 13, 0xFFE2E8F0, LEFT);
		addDiagBox(332, 188, 18, 18, 0xFFEF4444);
		addDiagText(358, 188, 128, "Backspace: del", 13, 0xFFE2E8F0, LEFT);

		addDiagText(26, 282, 448, "Tip: Click an empty cell while an event is selected to clone it.", 13, 0xFF94A3B8);
	}

	function buildSetVsEaseDiagram() {
		addDiagText(0, 18, DIAG_W, "'set' VS 'ease' TRANSITION", 16, 0xFF94A3B8);

		// 'set' graph
		addDiagBox(30, 56, 440, 114, 0xFF161D2E, 0xFF334155);
		addDiagText(42, 64, 220, "SET  (instant jump)", 14, 0xFFF2994A, LEFT);
		addDiagBox(54, 152, 392, 2, 0xFF475569);
		addDiagBox(54, 144, 170, 5, 0xFFF2994A);
		addDiagBox(224, 92, 5, 57, 0xFFF2994A);
		addDiagBox(224, 92, 222, 5, 0xFFF2994A);

		// 'ease' graph
		addDiagBox(30, 188, 440, 118, 0xFF161D2E, 0xFF334155);
		addDiagText(42, 196, 260, "EASE  (smooth over Ease Time)", 14, 0xFF56CCF2, LEFT);
		addDiagBox(54, 288, 392, 2, 0xFF475569);
		var steps:Int = 48;
		for (i in 0...steps) {
			var t:Float = i / (steps - 1);
			var yVal:Float = FlxEase.quadInOut(t);
			var px:Float = 54 + t * 388;
			var py:Float = 282 - yVal * 54;
			addDiagBox(px, py, 6, 6, 0xFF56CCF2);
		}
		addDiagText(54, 294, 392, "Time (beats) ->", 11, 0xFF94A3B8, RIGHT);
	}

	function buildPlayfieldsSaveDiagram() {
		addDiagText(0, 18, DIAG_W, "PLAYFIELDS & SAVING", 16, 0xFF94A3B8);

		var laneColors = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];
		for (pf in 0...2) {
			var px:Float = 34 + pf * 226;
			addDiagBox(px, 60, 204, 128, 0xFF161D2E, 0xFF334155);
			addDiagText(px + 10, 68, 184, 'Playfield $pf', 14, 0xFF56CCF2, LEFT);
			for (l in 0...4) {
				var lx:Float = px + 18 + l * 44;
				addDiagBox(lx, 102, 34, 34, 0xFF0F172A, laneColors[l]);
				addDiagBox(lx + 7, 109, 20, 20, laneColors[l]);
				addDiagBox(lx + 15, 140, 4, 36, 0xFF334155);
			}
		}

		// Arrow down to JSON file card
		addDiagBox(248, 198, 4, 26, 0xFF27AE60);
		addDiagText(238, 212, 24, "v", 18, 0xFF27AE60);

		addDiagBox(90, 236, 320, 74, 0xFF1E293B, 0xFF27AE60);
		addDiagBox(90, 236, 8, 74, 0xFF27AE60);
		addDiagText(114, 248, 280, "modchart.json", 18, 0xFFFFFFFF, LEFT);
		addDiagText(114, 276, 280, "Save / Save As  |  Auto-Save", 13, 0xFF86EFAC, LEFT);
	}
}

class ModchartEditorExitSubstate extends MusicBeatSubstate {
	public var exitFunc:Void->Void;

	override public function new(funcOnExit:Void->Void) {
		exitFunc = funcOnExit;
		super();
	}

	override public function create() {
		super.create();

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0;
		bg.scrollFactor.set();
		add(bg);
		FlxTween.tween(bg, {alpha: 0.6}, 0.4, {ease: FlxEase.quartInOut});

		var warning:FlxText = new FlxText(0, 0, 0, 'You have unsaved changes!\nAre you sure you want to exit?', 48);
		warning.alignment = CENTER;
		warning.screenCenter();
		warning.y -= 150;
		add(warning);

		var goBackButton:FlxUIButton = new FlxUIButton(0, 500, 'Go Back', function() {
			close();
		});
		goBackButton.scale.set(2.5, 2.5);
		goBackButton.updateHitbox();
		goBackButton.label.size = 12;
		goBackButton.autoCenterLabel();
		goBackButton.x = (FlxG.width * 0.3) - (goBackButton.width * 0.5);
		add(goBackButton);

		var exit:FlxUIButton = new FlxUIButton(0, 500, 'Exit without saving', function() {
			exitFunc();
		});
		exit.scale.set(2.5, 2.5);
		exit.updateHitbox();
		exit.label.size = 12;
		exit.label.fieldWidth = exit.width;
		exit.autoCenterLabel();

		exit.x = (FlxG.width * 0.7) - (exit.width * 0.5);
		add(exit);

		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
	}
}
#end