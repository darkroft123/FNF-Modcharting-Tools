package modcharting;

import flixel.math.FlxMath;
import haxe.Json;
import lime.utils.Assets;
#if LEATHER
import states.PlayState;
import game.Note;
import game.Conductor;
#if polymod
import polymod.backends.PolymodAssets;
#end
#end
#if sys
import sys.FileSystem;
import sys.io.File;
#end
#if hscript
import hscript.*;
#end
#if (HSCRIPT_ALLOWED && PSYCH && PSYCHVERSION >= "0.7")
import psychlua.HScript as FunkinHScript;
#end

using StringTools;

typedef ModchartJson = {
	var modifiers:Array<Array<Dynamic>>;
	var events:Array<Array<Dynamic>>;
	var playfields:Int;
}

class ModchartFile {
	// used for indexing
	public static inline final MOD_NAME = 0; // the modifier name
	public static inline final MOD_CLASS = 1; // the class/custom mod it uses
	public static inline final MOD_TYPE = 2; // the type, which changes if its for the player, opponent, a specific lane or all
	public static inline final MOD_PF = 3; // the playfield that mod uses
	public static inline final MOD_LANE = 4; // the lane the mod uses

	public static inline final EVENT_TYPE = 0; // event type (set or ease)
	public static inline final EVENT_DATA = 1; // event data
	public static inline final EVENT_REPEAT = 2; // event repeat data

	public static inline final EVENT_TIME = 0; // event time (in beats)
	public static inline final EVENT_SETDATA = 1; // event data (for sets)
	public static inline final EVENT_EASETIME = 1; // event ease time
	public static inline final EVENT_EASE = 2; // event ease
	public static inline final EVENT_EASEDATA = 3; // event data (for eases)

	public static inline final EVENT_REPEATBOOL = 0; // if event should repeat
	public static inline final EVENT_REPEATCOUNT = 1; // how many times it repeats
	public static inline final EVENT_REPEATBEATGAP = 2; // how many beats in between each repeat

	public var data:ModchartJson = null;
	public var renderer:PlayfieldRenderer;
	public var scriptListen:Bool = false;
	#if hscript
	public var customModifiers:Map<String, Dynamic> = new Map<String, Dynamic>();
	#end
	public var hasDifficultyModchart:Bool = false; // so it loads false as default!

	public function new(renderer:PlayfieldRenderer) {
		#if PSYCH
		#if (PSYCHVERSION >= "0.7")
		data = loadFromJson(PlayState.SONG.song.toLowerCase(),
			Difficulty.getString().toLowerCase() == null ? Difficulty.defaultList[PlayState.storyDifficulty] : Difficulty.getString().toLowerCase());
		#elseif (PSYCHVERSION < "0.7")
		data = loadFromJson(PlayState.SONG.song.toLowerCase(),
			CoolUtil.difficultyString().toLowerCase() == null ? CoolUtil.difficulties[PlayState.storyDifficulty] : CoolUtil.difficultyString().toLowerCase());
		#end
		#else
		data = loadFromJson(PlayState.SONG.song.toLowerCase(), PlayState.storyDifficultyStr);
		#end
		this.renderer = renderer;
		renderer.modchart = this;
		loadPlayfields();
		loadModifiers();
		loadEvents();
	}

	public function loadFromJson(folder:String, difficulty:String):ModchartJson // load da shit
	{
		var rawJson = null;
		var filePath = null;

		var folderShit:String = "";

		var moddyFile:String = Paths.json(#if PSYCH Paths.formatToSongPath(folder) #else PlayState.SONG.song #end + '/modchart-' + difficulty.toLowerCase());
		var moddyFile2:String = Paths.json(#if PSYCH Paths.formatToSongPath(folder) #else PlayState.SONG.song #end + '/modchart');

		#if MODS_ALLOWED
		var moddyFileMods:String = Paths.modsJson(#if PSYCH Paths.formatToSongPath(folder) #else PlayState.SONG.song #end
			+ '/modchart-'
			+ difficulty.toLowerCase());
		var moddyFileMods2:String = Paths.modsJson(#if PSYCH Paths.formatToSongPath(folder) #else PlayState.SONG.song #end + '/modchart');
		#end

		#if PSYCH
		try {
			#if sys
			#if MODS_ALLOWED
			if (FileSystem.exists(moddyFileMods) && difficulty.toLowerCase() != null)
				hasDifficultyModchart = true;
			if (FileSystem.exists(moddyFileMods2) && !FileSystem.exists(moddyFileMods))
				hasDifficultyModchart = false;
			else if (FileSystem.exists(moddyFileMods2) && difficulty.toLowerCase() == null && !FileSystem.exists(moddyFileMods))
				hasDifficultyModchart = false;
			#end

			if (FileSystem.exists(moddyFile) && difficulty.toLowerCase() != null)
				hasDifficultyModchart = true;
			if (FileSystem.exists(moddyFile) && !FileSystem.exists(moddyFile))
				hasDifficultyModchart = false;
			else if (FileSystem.exists(moddyFile2) && difficulty.toLowerCase() == null && !FileSystem.exists(moddyFile))
				hasDifficultyModchart = false;

			#if MODS_ALLOWED
			if (hasDifficultyModchart) {
				rawJson = File.getContent(moddyFileMods).trim();
				folderShit = moddyFileMods.replace('modchart-' + difficulty.toLowerCase() + '.json', "customMods/");

				trace('${difficulty} Modchart Found In Mods! loading modchart-${difficulty.toLowerCase()}.json');
			} else {
				rawJson = File.getContent(moddyFileMods2).trim();
				folderShit = moddyFileMods2.replace('modchart.json', "customMods/");

				trace('${difficulty} Modchart Has Not Been Found In Mods! loading modchart.json');
			}
			#end

			if (hasDifficultyModchart) {
				rawJson = File.getContent(moddyFile).trim();
				folderShit = moddyFile.replace('modchart-' + difficulty.toLowerCase() + '.json', "customMods/");

				trace('${difficulty} Modchart Found! loading modchart-${difficulty.toLowerCase()}.json');
			} else {
				rawJson = File.getContent(moddyFile2).trim();
				folderShit = moddyFile2.replace('modchart.json', "customMods/");

				trace('${difficulty} Modchart Has Not Been Found! loading modchart.json');
			}
			#else
			#if MODS_ALLOWED
			if (Assets.exists(moddyFileMods) && difficulty.toLowerCase() != null)
				hasDifficultyModchart = true;
			if (Assets.exists(moddyFileMods2) && !Assets.exists(moddyFileMods))
				hasDifficultyModchart = false;
			else if (Assets.exists(moddyFileMods2) && difficulty.toLowerCase() == null && !Assets.exists(moddyFileMods))
				hasDifficultyModchart = false;
			#end

			if (Assets.exists(moddyFile) && difficulty.toLowerCase() != null)
				hasDifficultyModchart = true;
			if (Assets.exists(moddyFile) && !Assets.exists(moddyFile))
				hasDifficultyModchart = false;
			else if (Assets.exists(moddyFile2) && difficulty.toLowerCase() == null && !Assets.exists(moddyFile))
				hasDifficultyModchart = false;

			#if MODS_ALLOWED
			if (hasDifficultyModchart) {
				rawJson = File.getContent(moddyFileMods).trim();
				folderShit = moddyFileMods.replace('modchart-' + difficulty.toLowerCase() + '.json', "customMods/");

				trace('${difficulty} Modchart Found In Mods! loading modchart-${difficulty.toLowerCase()}.json');
			} else {
				rawJson = File.getContent(moddyFileMods2).trim();
				folderShit = moddyFileMods2.replace('modchart.json', "customMods/");

				trace('${difficulty} Modchart Has Not Been Found In Mods! loading modchart.json');
			}
			#end

			if (hasDifficultyModchart) {
				rawJson = File.getContent(moddyFile).trim();
				folderShit = moddyFile.replace('modchart-' + difficulty.toLowerCase() + '.json', "customMods/");

				trace('${difficulty} Modchart Found! loading modchart-${difficulty.toLowerCase()}.json');
			} else {
				rawJson = File.getContent(moddyFile2).trim();
				folderShit = moddyFile2.replace('modchart.json', "customMods/");

				trace('${difficulty} Modchart Has Not Been Found! loading modchart.json');
			}
			#end
		} catch (e:Dynamic) {
			trace(e, ERROR);
		}
		#end

		if (rawJson == null) {
			try {
				hasDifficultyModchart = openfl.utils.Assets.exists(Paths.json("song data/" + folder + '/modchart-' + difficulty.toLowerCase()));
				#if MODS_ALLOWED
				if (hasDifficultyModchart) {
					#if LEATHER
					filePath = folderShit = PolymodAssets.getPath(filePath.replace('modchart-' + difficulty.toLowerCase() + '.json', "customMods/"));
					#else
					filePath = Paths.modsJson(folder + '/modchart-' + difficulty.toLowerCase());
					folderShit = filePath.replace('modchart-' + difficulty.toLowerCase() + '.json', "customMods/");
					#end

					trace('${difficulty} Modchart FolderShit Found In Mods! loading modchart-${difficulty.toLowerCase()}.json');
				} else {
					#if LEATHER
					filePath = Paths.json("song data/" + folder + '/modchart');
					folderShit = Asset.getPath(filePath.replace('modchart.json', "customMods/"));
					#else
					filePath = Paths.modsJson(folder + '/modchart');
					folderShit = filePath.replace('modchart.json', "customMods/");
					#end

					trace('${difficulty} Modchart Has No FolderShit Found In Mods! loading modchart.json');
				}
				#end

				if (hasDifficultyModchart) {
					#if LEATHER
					filePath = Paths.json("song data/" + folder + '/modchart-' + difficulty.toLowerCase());
					folderShit = Paths.getModPath(filePath.replace('modchart-' + difficulty.toLowerCase() + '.json', "customMods/"));
					#else
					filePath = Paths.json(folder + '/modchart-' + difficulty.toLowerCase());
					folderShit = filePath.replace('modchart-' + difficulty.toLowerCase() + '.json', "customMods/");
					#end

					trace('${difficulty} Modchart FolderShit Found! loading modchart-${difficulty.toLowerCase()}.json');
				} else {
					#if LEATHER
					filePath = Paths.json("song data/" + folder + '/modchart');
					folderShit = Paths.getModPath(filePath.replace('modchart.json', "customMods/"));
					#else
					filePath = Paths.json(folder + '/modchart');
					folderShit = filePath.replace('modchart.json', "customMods/");
					#end

					trace('${difficulty} Modchart Has No FolderShit Found! loading modchart.json');
				}
			} catch (e:Dynamic) {
				trace(e, ERROR);
			}

			trace(filePath);
            try{

                #if sys
                if (FileSystem.exists(filePath))
                    rawJson = File.getContent(filePath).trim();
                else
                #end // should become else if i think???
                if (Assets.exists(filePath))
                    rawJson = Assets.getText(filePath).trim();
            }
            catch(e){
                
            }
		}
        var json:ModchartJson = null;
		try {
			if (rawJson != null) {
				json = cast Json.parse(rawJson);
				trace('loaded json');
				trace(folderShit);

				#if (hscript && sys)
				if (FileSystem.isDirectory(folderShit)) {
					trace("folder le exists");
					for (file in FileSystem.readDirectory(folderShit)) {
						trace(file);
						if (file.endsWith('.hx')) // custom mods!!!!
						{
							var scriptStr = File.getContent(folderShit + file);
							var scriptInit:Dynamic = null;
							scriptInit = #if (HSCRIPT_ALLOWED && PSYCH && PSYCHVERSION >= "0.7") new FunkinHScript(null,
								scriptStr) #else new CustomModifierScript(scriptStr) #end;
							customModifiers.set(file.replace(".hx", ""), scriptInit);
							trace('loaded custom mod: ' + file);
						}
					}
				}
				#end
			} else {
				json = {modifiers: [], events: [], playfields: 1};
			}
		} catch (e) {
			return cast {modifiers: [], events: [], playfields: 1};
		}
		return json;
	}

	public function loadEmpty() {
		data.modifiers = [];
		data.events = [];
		data.playfields = 1;
	}

	public function loadModifiers()
	{
		if (data == null || renderer == null)
			return;

		renderer.modifierTable.clear();

		for (i in data.modifiers)
		{
			ModchartFuncs.startMod(
				i[MOD_NAME],
				i[MOD_CLASS],
				i[MOD_TYPE],
				Std.parseInt(i[MOD_PF]),
				renderer.instance
			);

			if (i[MOD_LANE] != null)
			{
				var laneData:Dynamic = i[MOD_LANE];

				if (Std.isOfType(laneData, String) && Std.string(laneData).indexOf(",") != -1)
				{
					var lanes:Array<Int> = [];

					for (laneStr in Std.string(laneData).split(","))
					{
						var lane = Std.parseInt(StringTools.trim(laneStr));

						if (!Math.isNaN(lane))
							lanes.push(lane);
					}

					ModchartFuncs.setModTargetLane(
						i[MOD_NAME],
						lanes,
						renderer.instance
					);
				}
				else
				{
					ModchartFuncs.setModTargetLane(
						i[MOD_NAME],
						laneData,
						renderer.instance
					);
				}
			}
		}

		renderer.modifierTable.reconstructTable();
	}
	public function loadPlayfields() {
		if (data == null || renderer == null)
			return;

		renderer.playfields = [];
		for (i in 0...data.playfields)
			renderer.addNewPlayfield(0, 0, 0, 1);
	}

	public function loadEvents() {
		if (data == null || renderer == null)
			return;
		renderer.eventManager.clearEvents();
		renderer.eventManager.deferSort = true;
		ModchartFuncs.resetShiftCounters();
		for (i in data.events) {
			if (i[EVENT_REPEAT] == null) // add repeat data if it doesnt exist
				i[EVENT_REPEAT] = [false, 1, 0];

			if (i[EVENT_REPEAT][EVENT_REPEATBOOL]) {
				for (j in 0...(Std.int(i[EVENT_REPEAT][EVENT_REPEATCOUNT]) + 1)) {
					addEvent(i, (j * i[EVENT_REPEAT][EVENT_REPEATBEATGAP]), j);
				}
			} else {
				addEvent(i, 0, -1);
			}
		}
		renderer.eventManager.deferSort = false;
		renderer.eventManager.sortEvents();
		for (mod in renderer.modifierTable.modsArray) if (Std.isOfType(mod, Modifier.SpeedModifier)) {
			var sm:Modifier.SpeedModifier = cast mod;
			for (ev in data.events) if (ev[EVENT_TYPE] == "ease" && Std.parseFloat(Std.string(ev[EVENT_DATA][EVENT_EASETIME])) <= 0) {
				var parts = ModchartUtil.splitArgs(Std.string(ev[EVENT_DATA][EVENT_EASEDATA]));
				for (p in 0...Math.floor(parts.length / 2))
					if (parts[p * 2 + 1].trim() == sm.tag)
						sm.addSegment(ModchartUtil.getTimeFromBeat(Std.parseFloat(Std.string(ev[EVENT_DATA][EVENT_TIME]))), Std.parseFloat(parts[p * 2].trim()));
			}
		}
	}

	public function addEvent(i:Array<Dynamic>, ?beatOffset:Float = 0, repeatStep:Int = -1) {
		var rawTime:Dynamic = i[EVENT_DATA][EVENT_TIME];
		var times:Array<Float> = [];
		var stepForTime:Int = repeatStep >= 0 ? repeatStep : 0;

		if (Std.isOfType(rawTime, String)) {
			var timeStr:String = rawTime;
			var timeParts = ModchartUtil.splitArgs(timeStr);
			for (t in timeParts) {
				var parsed = ModchartUtil.resolveNumeric(t, beatOffset, stepForTime);
				if (!Math.isNaN(parsed))
					times.push(parsed + beatOffset);
			}
		} else {
			var parsed:Float = rawTime;
			if (!Math.isNaN(parsed))
				times.push(parsed + beatOffset);
		}

		if (times.length == 0) times.push(0);

		switch (i[EVENT_TYPE]) {
			case "ease":
				var fullArgsStr:String = i[EVENT_DATA][EVENT_EASEDATA];
				var args = ModchartUtil.splitArgs(fullArgsStr);
				var pairCount = Math.floor(args.length / 2);

				var easeTimeRaw:String = Std.string(i[EVENT_DATA][EVENT_EASETIME]);
				var easeTimeParts = ModchartUtil.splitArgs(easeTimeRaw);
				var easeTimes:Array<Float> = [];
				for (t in easeTimeParts) {
					var parsed = ModchartUtil.resolveNumeric(t, times[0], stepForTime);
					if (!Math.isNaN(parsed)) easeTimes.push(parsed);
				}
				if (easeTimes.length == 0) easeTimes.push(1);

				var easeRaw:String = Std.string(i[EVENT_DATA][EVENT_EASE]);
				var eases = ModchartUtil.splitArgs(easeRaw);
				if (eases.length == 0) eases.push("linear");

				for (p in 0...pairCount) {
					var rawValStr = args[p * 2];
					var pairData = rawValStr + "," + args[p * 2 + 1];
					var pairTime = times.length > p ? times[p] : times[times.length - 1];
					var pairEaseTime = easeTimes.length > p ? easeTimes[p] : easeTimes[easeTimes.length - 1];
					var pairEase = eases.length > p ? eases[p] : eases[eases.length - 1];

					if (repeatStep >= 0) {
						ModchartFuncs.ease(pairTime, pairEaseTime, pairEase, pairData, renderer.instance, null, repeatStep);
					} else if (times.length > 1 && pairCount == 1) {
						for (tIdx in 0...times.length) {
							var tVal = times[tIdx];
							var etVal = easeTimes.length > tIdx ? easeTimes[tIdx] : pairEaseTime;
							var eVal = eases.length > tIdx ? eases[tIdx] : pairEase;
							ModchartFuncs.ease(tVal, etVal, eVal, pairData, renderer.instance, null, tIdx);
						}
					} else {
						var shiftSteps = ModchartUtil.getShiftCount(rawValStr);
						if (shiftSteps > 1) {
							var stepGap:Float = (pairEaseTime > 0) ? pairEaseTime : ((i[EVENT_REPEAT] != null && i[EVENT_REPEAT][EVENT_REPEATBEATGAP] > 0) ? Std.parseFloat(Std.string(i[EVENT_REPEAT][EVENT_REPEATBEATGAP])) : 1.0);
							for (s in 0...shiftSteps) {
								ModchartFuncs.ease(pairTime + (s * stepGap), pairEaseTime, pairEase, pairData, renderer.instance, null, s);
							}
						} else {
							ModchartFuncs.ease(pairTime, pairEaseTime, pairEase, pairData, renderer.instance, null, -1);
						}
					}
				}
			case "set":
				var fullArgsStr:String = i[EVENT_DATA][EVENT_SETDATA];
				var args = ModchartUtil.splitArgs(fullArgsStr);
				var pairCount = Math.floor(args.length / 2);
				for (p in 0...pairCount) {
					var rawValStr = args[p * 2];
					var pairData = rawValStr + "," + args[p * 2 + 1];
					var pairTime = times.length > p ? times[p] : times[times.length - 1];

					if (repeatStep >= 0) {
						ModchartFuncs.set(pairTime, pairData, renderer.instance, repeatStep);
					} else if (times.length > 1 && pairCount == 1) {
						for (tIdx in 0...times.length) {
							ModchartFuncs.set(times[tIdx], pairData, renderer.instance, tIdx);
						}
					} else {
						var shiftSteps = ModchartUtil.getShiftCount(rawValStr);
						if (shiftSteps > 1) {
							var stepGap:Float = (i[EVENT_REPEAT] != null && i[EVENT_REPEAT][EVENT_REPEATBEATGAP] > 0) ? Std.parseFloat(Std.string(i[EVENT_REPEAT][EVENT_REPEATBEATGAP])) : 1.0;
							for (s in 0...shiftSteps) {
								ModchartFuncs.set(pairTime + (s * stepGap), pairData, renderer.instance, s);
							}
						} else {
							ModchartFuncs.set(pairTime, pairData, renderer.instance, -1);
						}
					}
				}
			case "hscript":
				// maybe just run some code???
		}
	}

	public function createDataFromRenderer() // a way to convert script modcharts into json modcharts
	{
		if (renderer == null)
			return;

		data.playfields = renderer.playfields.length;
		scriptListen = true;
	}
}

#if hscript
class CustomModifierScript {
	public var interp:Interp = null;

	var script:Expr;
	var parser:Parser;

	public function new(scriptStr:String) {
		parser = new Parser();
		parser.allowTypes = true;
		parser.allowMetadata = true;
		parser.allowJSON = true;

		try {
			interp = new Interp();
			script = parser.parseString(scriptStr); // load da shit
			interp.execute(script);
		} catch (e) {
			lime.app.Application.current.window.alert(e.message, 'Error on custom mod .hx!');
			return;
		}
		init();
	}

	public function init() {
		if (interp == null)
			return;

		#if LEATHER
		interp.variables.set('mod', Modifier); // the game crashes without this???????? what??????????? -- fue glow
		#end

		interp.variables.set('Math', Math);
		interp.variables.set('PlayfieldRenderer', PlayfieldRenderer);
		interp.variables.set('ModchartUtil', ModchartUtil);
		interp.variables.set('Modifier', Modifier);
		interp.variables.set('ModifierSubValue', Modifier.ModifierSubValue);
		interp.variables.set('BeatXModifier', Modifier.BeatXModifier);
		interp.variables.set('NoteMovement', NoteMovement);
		interp.variables.set('NotePositionData', NotePositionData);
		interp.variables.set('ModchartFile', ModchartFile);
		interp.variables.set('FlxG', flixel.FlxG);
		interp.variables.set('FlxSprite', flixel.FlxSprite);
		interp.variables.set('FlxMath', FlxMath);
		interp.variables.set('FlxCamera', flixel.FlxCamera);
		interp.variables.set('FlxTimer', flixel.util.FlxTimer);
		interp.variables.set('FlxTween', flixel.tweens.FlxTween);
		interp.variables.set('FlxEase', flixel.tweens.FlxEase);
		interp.variables.set('PlayState', #if (PSYCH && PSYCHVERSION >= "0.7") states.PlayState #else PlayState #end);
		interp.variables.set('game', #if (PSYCH && PSYCHVERSION >= "0.7") states.PlayState.instance #else PlayState.instance #end);
		interp.variables.set('Paths', #if (PSYCH && PSYCHVERSION >= "0.7") backend.Paths #else Paths #end);
		interp.variables.set('Conductor', #if (PSYCH && PSYCHVERSION >= "0.7") backend.Conductor #else Conductor #end);
		interp.variables.set('StringTools', StringTools);
		interp.variables.set('Note', #if (PSYCH && PSYCHVERSION >= "0.7") objects.Note #else Note #end);

		#if PSYCH
		interp.variables.set('ClientPrefs', #if (PSYCHVERSION >= "0.7") backend.ClientPrefs #else ClientPrefs #end);
		interp.variables.set('ColorSwap', #if (PSYCHVERSION >= "0.7") shaders.ColorSwap #else ColorSwap #end);
		#end
	}

	public function call(event:String, args:Array<Dynamic>) {
		if (interp == null)
			return;
		if (interp.variables.exists(event)) // make sure it exists
		{
			try {
				if (args.length > 0)
					Reflect.callMethod(null, interp.variables.get(event), args);
				else
					interp.variables.get(event)(); // if function doesnt need an arg
			} catch (e) {
				lime.app.Application.current.window.alert(e.message, 'Error on custom mod .hx!');
			}
		}
	}

	public function initMod(mod:Modifier) {
		call("initMod", [mod]);
	}

	public function destroy() {
		interp = null;
	}
}
#end
