package modcharting;

import flixel.tweens.FlxEase;
import flixel.math.FlxMath;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.util.FlxColor;
#if LEATHER
import states.PlayState;
import game.Note;
import game.StrumNote;
import game.Conductor;
import utilities.CoolUtil;
import modding.scripts.languages.LuaScript;
#elseif (PSYCH && PSYCHVERSION >= "0.7")
import states.PlayState;
import objects.Note;
#else
import PlayState;
import Note;
#end
import lime.math.Vector4;
import haxe.ds.List;
import flixel.group.FlxGroup.FlxTypedGroup;
#if hxnoise
import hxnoise.Perlin;
#end

using StringTools;

enum ModifierType {
	ALL;
	PLAYERONLY;
	OPPONENTONLY;
	LANESPECIFIC;
}

class TimeVector extends Vector4 {
	public var startDist:Float;
	public var endDist:Float;
	public var next:TimeVector;

	public function new(x:Float = 0, y:Float = 0, z:Float = 0, w:Float = 0) {
		super(x, y, z, w);
		startDist = 0.0;
		endDist = 0.0;
		next = null;
	}
}

class ModifierSubValue {
	public var value:Float = 0.0;
	public var baseValue:Float = 0.0;
	// Optional string sidecar: lets a subvalue carry an id/name instead of a
	// number (e.g. CameraModifier's "layer" accepts an object id like "gf").
	public var name:String = null;
	public var autoReturn:Bool = false;

	public function new(value:Float, ?autoReturn:Bool = false) {
		this.value = value;
		baseValue = value;
		this.autoReturn = autoReturn;
	}
}

class Modifier {
	public var baseValue:Float = 0;
	public var currentValue:Float = 0;
	public var autoReturn:Bool = false;
	public var subValues:Map<String, ModifierSubValue> = new Map<String, ModifierSubValue>();
	private var _subValCache:Array<ModifierSubValue> = null;
	public var tag:String = '';
	public var type:ModifierType = ALL;
	public var playfield:Int = -1;
	public var targetLane:Int = -1;
	public var targetLanes:Array<Int> = null;
	public var instance:ModchartMusicBeatState = null;
	public var renderer:PlayfieldRenderer = null;

	public static var beat:Float = 0;

	public var notes:FlxTypedGroup<Note>;

	// reusable scratch so getIncomingAngle stops allocating a new [0,0] per call
	public var _incomingAngleScratch:Array<Float> = [0, 0];

	public function new(tag:String, ?type:ModifierType = ALL, ?playfield:Int = -1) {
		this.tag = tag;
		this.type = type;
		this.playfield = playfield;

		setupSubValues();
	}

	public function getNotePath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (currentValue != baseValue) {
			noteMath(noteData, lane, curPos, pf);
		}
	}

	public function getStrumPath(noteData:NotePositionData, lane:Int, pf:Int) {
		if (currentValue != baseValue) {
			strumMath(noteData, lane, pf);
		}
	}

	public function getIncomingAngle(lane:Int, curPos:Float, pf:Int):Array<Float> {
		if (currentValue != baseValue) {
			var r = incomingAngleMath(lane, curPos, pf);
			if (r != null) {
				_incomingAngleScratch[0] = r[0];
				_incomingAngleScratch[1] = r[1];
			} else {
				_incomingAngleScratch[0] = 0;
				_incomingAngleScratch[1] = 0;
			}
		} else {
			_incomingAngleScratch[0] = 0;
			_incomingAngleScratch[1] = 0;
		}
		return _incomingAngleScratch;
	}

	// cur pos is how close the note is to the strum, need to edit for boost and accel
	public function getNoteCurPos(lane:Int, curPos:Float, pf:Int) {
		if (currentValue != baseValue)
			curPos = curPosMath(lane, curPos, pf);
		return curPos;
	}

	// usually fnf does *0.45 to slow the scroll speed a little, thats what this is
	// kinda just called it notedist cuz idk what else to call it,
	// using it for reverse/scroll speed changes ig
	public function getNoteDist(noteDist:Float, lane:Int, curPos:Float, pf:Int) {
		if (currentValue != baseValue)
			noteDist = noteDistMath(noteDist, lane, curPos, pf);

		return noteDist;
	}

	public dynamic function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {} // for overriding (and for custom mods with hscript)

	public dynamic function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {}

	public dynamic function incomingAngleMath(lane:Int, curPos:Float, pf:Int):Array<Float> {
		return [0, 0];
	}

	public dynamic function curPosMath(lane:Int, curPos:Float, pf:Int) {
		return curPos;
	}

	public dynamic function noteDistMath(noteDist:Float, lane:Int, curPos:Float, pf:Int):Float {
		return noteDist;
	}

	public dynamic function setupSubValues() {}

	public dynamic function gatherExtraStrumData(pf:Int):Array<NotePositionData> { return null; }

	public dynamic function hasExtraStrumData():Bool { return false; }

	public dynamic function gatherExtraNoteData(pf:Int):Array<NotePositionData> { return null; }

	public dynamic function hasExtraNoteData():Bool { return false; }

	public dynamic function onEvent(val:Float, time:Float, ease:String, beat:Float):Void {}

	public dynamic function onSubModEvent(subMod:String, val:Float, time:Float, ease:String, beat:Float):Void {}

	public inline function checkPlayField(pf:Int):Bool // returns true if should display on current playfield
	{
		return (playfield == -1) || (pf == playfield);
	}

	public function checkLane(lane:Int):Bool // returns true if should display on current lane
	{
		switch (type) {
			case LANESPECIFIC:
				if (targetLanes != null && targetLanes.length > 0)
					return targetLanes.indexOf(lane) != -1;
				return lane == targetLane;
			case PLAYERONLY:
				return lane >= NoteMovement.keyCount;
			case OPPONENTONLY:
				return lane < NoteMovement.keyCount;
			default: // so haxe shuts the fuck up
		}
		return true;
	}

	public inline function isDownscroll():Bool {
		if (renderer != null) return renderer.isDownscroll;
		if (instance != null) return ModchartUtil.getDownscroll(instance);
		return false;
	}

	public inline function isMiddlescroll():Bool {
		return instance != null && renderer != null && renderer.isMiddlescroll;
	}

	public function reset() // for the editor
	{
		currentValue = baseValue;
		for (subMod in subValues)
			subMod.value = subMod.baseValue;
	}

	public function destroy() {}

	public function copy() {
		// for custom mods to copy from the stored ones in the map
		var mod:Modifier = new Modifier(this.tag, this.type, this.playfield);
		mod.noteMath = this.noteMath;
		mod.strumMath = this.strumMath;
		mod.incomingAngleMath = this.incomingAngleMath;
		mod.curPosMath = this.curPosMath;
		mod.noteDistMath = this.noteDistMath;
		mod.currentValue = this.currentValue;
		mod.baseValue = this.currentValue;
		mod.subValues = this.subValues;
		mod.targetLane = this.targetLane;
		mod.targetLanes = this.targetLanes;
		mod.instance = this.instance;
		mod.renderer = this.renderer;
		return mod;
	}

	public function createSubMod(name:String, startVal:Float) {
		subValues.set(name, new ModifierSubValue(startVal));
		_subValCache = null;
	}

	public function getSub(key:String, ?altKey:String, def:Float = 0.0):Float {
		if (subValues.exists(key)) return subValues.get(key).value;
		if (altKey != null && subValues.exists(altKey)) return subValues.get(altKey).value;
		return def;
	}

	public function hasActiveSubValues():Bool {
		if (_subValCache == null) {
			_subValCache = [for (sub in subValues) sub];
		}
		for (i in 0..._subValCache.length) {
			var sub = _subValCache[i];
			if (sub.value != sub.baseValue)
				return true;
		}
		return false;
	}

	public function normalizeSubModName(subMod:String):String {
		return subMod;
	}
}

/**
 * Global base modifier class for temporary, event-driven modifiers (such as CopyStrum, CopySprite/CopyNote, Bump, Pulse, etc.).
 * Any modifier extending SetTweenModifier automatically enters on an event with `val` (e.g. 1.0, 50, etc.)
 * and tweens down to its `baseValue` (0.0) over the event time, cleaning up its active presence in the editor once finished.
 * It contains NO hardcoded submods, making it universally reusable for any modifier.
 */
class SetTweenModifier extends Modifier {
	public function new(tag:String, ?type:ModifierType = ALL, ?playfield:Int = -1) {
		super(tag, type, playfield);
		autoReturn = true;
		baseValue = 0.0;
		currentValue = 0.0;
	}

	override function onEvent(val:Float, time:Float, ease:String, beat:Float):Void {
		currentValue = val;
		if (val <= 0.001)
			reset();
	}

	public inline function isActive():Bool {
		return currentValue > 0.001;
	}
}

// adding drunk and tipsy for all axis because i can

class DrunkXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('phaseShift', new ModifierSubValue(0));
	}

	function drunkMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		return currentValue * (Math.cos(((Conductor.songPosition * 0.001)
			+ ((lane % NoteMovement.keyCount) * ((subValues.get('phaseShift').value * 0.2) + 0.2))
			+ (curPos * 0.45) * (((subValues.get('period')
				.value * 10) + 10) / FlxG.height)) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2)) * Note.swagWidth * 0.5);
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += drunkMath(noteData, lane, curPos, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class DrunkYModifier extends DrunkXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += drunkMath(noteData, lane, curPos, pf);
	}
}

class DrunkZModifier extends DrunkXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += drunkMath(noteData, lane, curPos, pf);
	}
}

// schmovin because the built in ones kinda suck lol

class SchmovinDrunkXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('phaseShift', new ModifierSubValue(0));
	}

	function applyDrunk(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var offset = subValues.get('phaseShift').value;
		var period = subValues.get('period').value;
		var speed = (subValues.get('speed').value * states.PlayState.songMultiplier);

		var phaseShift = ((lane % NoteMovement.keyCount) * 0.5) + offset + ((curPos) * period / 3) / 222 * Math.PI;
		return Math.sin((((cast(FlxG.state, MusicBeatState).curDecStep / Conductor.timeScale[0]) + 1) * speed) / 4 * Math.PI
			+ phaseShift) * (Note.swagWidth / 2) * currentValue;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += applyDrunk(noteData, lane, curPos, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class SchmovinDrunkYModifier extends SchmovinDrunkXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += applyDrunk(noteData, lane, curPos, pf);
	}
}

class SchmovinDrunkZModifier extends SchmovinDrunkXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += applyDrunk(noteData, lane, curPos, pf);
	}
}

class SchmovinTipsyXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('phaseShift', new ModifierSubValue(0));
	}

	function applyTipsy(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var offset = subValues.get('phaseShift').value;
		var speed = (subValues.get('speed').value * states.PlayState.songMultiplier);

		return Math.sin(((cast(FlxG.state, states.MusicBeatState).curDecStep / Conductor.timeScale[1]) + 1) * speed / 4 * Math.PI
			+ (lane % PlayState.SONG.keyCount)
			+ offset) * (Note.swagWidth / 2) * currentValue;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += applyTipsy(noteData, lane, curPos, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class SchmovinTipsyYModifier extends SchmovinTipsyXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += applyTipsy(noteData, lane, curPos, pf);
	}
}

class SchmovinTipsyZModifier extends SchmovinTipsyXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += applyTipsy(noteData, lane, curPos, pf);
	}
}


class TipsyXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += currentValue * (Math.cos((Conductor.songPosition * 0.001 * (1.2) +
			(lane % NoteMovement.keyCount) * (2.0)) * (5) * subValues.get('speed')
			.value * 0.2) * Note.swagWidth * 0.4);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class TipsyYModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += currentValue * (Math.cos((Conductor.songPosition * 0.001 * (1.2) +
			(lane % NoteMovement.keyCount) * (2.0)) * (5) * subValues.get('speed')
			.value * 0.2) * Note.swagWidth * 0.4);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class TipsyZModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += currentValue * (Math.cos((Conductor.songPosition * 0.001 * (1.2) +
			(lane % NoteMovement.keyCount) * (2.0)) * (5) * subValues.get('speed')
			.value * 0.2) * Note.swagWidth * 0.4);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class ReverseModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var scrollSwitch = isDownscroll() ? -520 : 520;
		noteData.y += scrollSwitch * currentValue;
	}

	override function noteDistMath(noteDist:Float, lane:Int, curPos:Float, pf:Int) {
		return noteDist * (1 - (currentValue * 2));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class SplitModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 1.0;
		subValues.set('VarA', new ModifierSubValue(0.0));
		subValues.set('VarB', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var scrollSwitch = isDownscroll() ? -520 : 520;

		var laneThing = lane % NoteMovement.keyCount;

		if (laneThing > 1)
			noteData.y += scrollSwitch * subValues.get('VarA').value;

		if (laneThing < 2)
			noteData.y += scrollSwitch * subValues.get('VarB').value;
	}

	override function noteDistMath(noteDist:Float, lane:Int, curPos:Float, pf:Int) {
		var laneThing = lane % NoteMovement.keyCount;

		if (laneThing > 1)
			return noteDist * (1 - (subValues.get('VarA').value * 2));

		if (laneThing < 2)
			return noteDist * (1 - (subValues.get('VarB').value * 2));

		return noteDist;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}

	override function reset() {
		super.reset();
		baseValue = 0.0;
		currentValue = 1.0;
	}
}

class CrossModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 1.0;
		subValues.set('VarA', new ModifierSubValue(0.0));
		subValues.set('VarB', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var scrollSwitch = isDownscroll() ? -520 : 520;

		var laneThing = lane % NoteMovement.keyCount;

		if (laneThing > 0 && laneThing < 3)
			noteData.y += scrollSwitch * subValues.get('VarA').value;

		if (laneThing == 0 || laneThing == 3)
			noteData.y += scrollSwitch * subValues.get('VarB').value;
	}

	override function noteDistMath(noteDist:Float, lane:Int, curPos:Float, pf:Int) {
		var laneThing = lane % NoteMovement.keyCount;

		if (laneThing > 0 && laneThing < 3)
			return noteDist * (1 - (subValues.get('VarA').value * 2));

		if (laneThing == 0 || laneThing == 3)
			return noteDist * (1 - (subValues.get('VarB').value * 2));

		return noteDist;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}

	override function reset() {
		super.reset();
		baseValue = 0.0;
		currentValue = 1.0;
	}
}

class AlternateModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 1.0;
		subValues.set('VarA', new ModifierSubValue(0.0));
		subValues.set('VarB', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var scrollSwitch = isDownscroll() ? -520 : 520;
		if (lane % 2 == 1)
			noteData.y += scrollSwitch * subValues.get('VarA').value;

		if (lane % 2 == 0)
			noteData.y += scrollSwitch * subValues.get('VarB').value;
	}

	override function noteDistMath(noteDist:Float, lane:Int, curPos:Float, pf:Int) {
		if (lane % 2 == 1)
			return noteDist * (1 - (subValues.get('VarA').value * 2));

		if (lane % 2 == 0)
			return noteDist * (1 - (subValues.get('VarB').value * 2));

		return noteDist;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}

	override function reset() {
		super.reset();
		baseValue = 0.0;
		currentValue = 1.0;
	}
}

class IncomingAngleModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));
		currentValue = 1.0;
	}

	override function incomingAngleMath(lane:Int, curPos:Float, pf:Int) {
		return [subValues.get('x').value, subValues.get('y').value];
	}

	override function reset() {
		super.reset();
		currentValue = 1.0; // the code that stop the mod from running gets confused when it resets in the editor i guess??
	}
}

class RotateModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));

		subValues.set('rotatePointX', new ModifierSubValue((FlxG.width / 2) - (NoteMovement.arrowSize / 2)));
		subValues.set('rotatePointY', new ModifierSubValue((FlxG.height / 2) - (NoteMovement.arrowSize / 2)));
		currentValue = 1.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var xPos = NoteMovement.defaultStrumX[lane];
		var yPos = NoteMovement.defaultStrumY[lane];
		var rotX = ModchartUtil.getCartesianCoords3D(subValues.get('x').value, 90, xPos - subValues.get('rotatePointX').value);
		noteData.x += rotX.x + subValues.get('rotatePointX').value - xPos;
		var rotXZ = rotX.z;
		var rotY = ModchartUtil.getCartesianCoords3D(90, subValues.get('y').value, yPos - subValues.get('rotatePointY').value);
		noteData.y += rotY.y + subValues.get('rotatePointY').value - yPos;
		noteData.z += rotXZ + rotY.z;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}

	override function reset() {
		super.reset();
		currentValue = 1.0;
	}
}

class StrumLineRotateModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));
		subValues.set('z', new ModifierSubValue(90.0));
		currentValue = 1.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var laneShit = lane % NoteMovement.keyCount;
		var offsetThing = 0.5;
		var halfKeyCount = NoteMovement.keyCount / 2;
		if (lane < halfKeyCount) {
			offsetThing = -0.5;
			laneShit = lane + 1;
		}
		var distFromCenter = ((laneShit) - halfKeyCount) + offsetThing; // theres probably an easier way of doing this
		// basically
		// 0 = 1.5
		// 1 = 0.5
		// 2 = -0.5
		// 3 = -1.5
		// so if you then multiply by the arrow size, all notes should be in the same place
		noteData.x += -distFromCenter * NoteMovement.arrowSize;

		var upscroll = !isDownscroll();


		var q = SimpleQuaternion.fromEuler(subValues.get('z').value, subValues.get('x').value,
			(upscroll ? -subValues.get('y').value : subValues.get('y').value)); // i think this is the right order???
		// q = SimpleQuaternion.normalize(q); //dont think its too nessessary???
		noteData.x += q.x * distFromCenter * NoteMovement.arrowSize;
		noteData.y += q.y * distFromCenter * NoteMovement.arrowSize;
		noteData.z += q.z * distFromCenter * NoteMovement.arrowSize;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}

	override function reset() {
		super.reset();
		currentValue = 1.0;
	}
}

class BumpyModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += currentValue * 40 * Math.sin(curPos * 0.01 * (subValues.get('speed').value * states.PlayState.songMultiplier));
	}
}

class XModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.x += currentValue;
	}
}

class YModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.y += currentValue;
	}
}

class ZModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.z += currentValue;
	}
}

class PitchModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleX += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.angleX += currentValue;
	}
}

class YawModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleY += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.angleY += currentValue;
	}
}

class ConfusionModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleZ += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.angleZ += currentValue;
	}
}

class AngleXModifier extends Modifier {
	var _rollSub:ModifierSubValue;
	override function setupSubValues() { subValues.set('roll', _rollSub = new ModifierSubValue(0.0)); }
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleX += currentValue + _rollSub.value * (-curPos * 0.5);
	}
	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) { noteData.angleX += currentValue; }
}

class AngleYModifier extends Modifier {
	var _twirlSub:ModifierSubValue;
	override function setupSubValues() { subValues.set('twirl', _twirlSub = new ModifierSubValue(0.0)); }
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleY += currentValue + _twirlSub.value * (-curPos * 0.5);
	}
	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) { noteData.angleY += currentValue; }
}

class NoteRotBaseModifier extends Modifier {
	static inline final DEG_TO_RAD:Float = 0.017453292519943295;
	var _lastAngle:Float = Math.NaN;
	var _cachedCos:Float = 1.0;
	var _cachedSin:Float = 0.0;

	inline function updateTrigCache(deg:Float):Void {
		if (_lastAngle != deg) {
			_lastAngle = deg;
			var rad:Float = deg * DEG_TO_RAD;
			_cachedCos = Math.cos(rad);
			_cachedSin = Math.sin(rad);
		}
	}

	inline function getStrumPivot(lane:Int, useY:Bool):Float {
		var kc:Int = NoteMovement.keyCount;
		var start:Int = (lane < kc) ? 0 : kc;
		var end:Int = (lane < kc) ? kc : NoteMovement.totalKeyCount;
		var arr = useY ? NoteMovement.defaultStrumY : NoteMovement.defaultStrumX;
		if (end <= start || arr.length < end)
			return ((useY ? FlxG.height : FlxG.width) - NoteMovement.arrowSize) * 0.5;
		var minV:Float = arr[start];
		var maxV:Float = arr[start];
		for (i in (start + 1)...end) {
			if (arr[i] < minV) minV = arr[i];
			if (arr[i] > maxV) maxV = arr[i];
		}
		return (minV + maxV) * 0.5;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) { noteMath(noteData, lane, 0, pf); }
}

class NoteRotXModifier extends NoteRotBaseModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (currentValue == 0) return;
		updateTrigCache(currentValue);
		var px:Float = getStrumPivot(lane, false), py:Float = getStrumPivot(lane, true);
		var y:Float = noteData.y - py;
		var ry:Float = y * _cachedCos - noteData.z * _cachedSin;
		var persp:Float = 650.0 / Math.max(80.0, 650.0 - (y * _cachedSin + noteData.z * _cachedCos));
		noteData.x = px + (noteData.x - px) * persp;
		noteData.y = py + ry * persp;
		noteData.scaleX *= persp;
		noteData.scaleY *= persp;
		noteData.angleX += currentValue;
		noteData.usePersp3D = true;
	}
}

class NoteRotYModifier extends NoteRotBaseModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (currentValue == 0) return;
		updateTrigCache(currentValue);
		var px:Float = getStrumPivot(lane, false), py:Float = getStrumPivot(lane, true);
		var x:Float = noteData.x - px;
		var rx:Float = x * _cachedCos + noteData.z * _cachedSin;
		var persp:Float = 650.0 / Math.max(80.0, 650.0 - (-x * _cachedSin + noteData.z * _cachedCos));
		noteData.x = px + rx * persp;
		noteData.y = py + (noteData.y - py) * persp;
		noteData.scaleX *= persp;
		noteData.scaleY *= persp;
		noteData.angleY += currentValue;
		noteData.usePersp3D = true;
	}
}

class PlayfieldRotModifier extends Modifier {
	static inline final DEG_TO_RAD:Float = 0.017453292519943295;
	var _xSub:ModifierSubValue;
	var _ySub:ModifierSubValue;
	var _zSub:ModifierSubValue;

	static inline function wrap360(deg:Float):Float {
		var r:Float = deg % 360.0;
		return r < 0 ? r + 360.0 : r;
	}

	override function setupSubValues() {
		subValues.set('x', _xSub = new ModifierSubValue(0.0));
		subValues.set('y', _ySub = new ModifierSubValue(0.0));
		subValues.set('z', _zSub = new ModifierSubValue(0.0));
		currentValue = 1.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var degX:Float = wrap360(_xSub.value * currentValue);
		var degY:Float = wrap360(_ySub.value * currentValue);
		var degZ:Float = wrap360(_zSub.value * currentValue);
		if (degX == 0 && degY == 0 && degZ == 0) return;

		var cx:Float = (FlxG.width - NoteMovement.arrowSize) * 0.5;
		var cy:Float = (FlxG.height - NoteMovement.arrowSize) * 0.5;
		var x:Float = noteData.x - cx, y:Float = noteData.y - cy, z:Float = noteData.z;

		if (degX != 0) {
			var r = degX * DEG_TO_RAD, c = Math.cos(r), s = Math.sin(r), ny = y * c - z * s;
			z = y * s + z * c; y = ny;
		}
		if (degY != 0) {
			var r = degY * DEG_TO_RAD, c = Math.cos(r), s = Math.sin(r), nx = x * c + z * s;
			z = -x * s + z * c; x = nx;
		}
		if (degZ != 0) {
			var r = degZ * DEG_TO_RAD, c = Math.cos(r), s = Math.sin(r), nx = x * c - y * s;
			y = x * s + y * c; x = nx;
		}

		noteData.x = x + cx;
		noteData.y = y + cy;
		noteData.z = z;
		noteData.angleX += degX;
		noteData.angleY += degY;
		noteData.angleZ += degZ;
		if (degX != 0 || degY != 0) noteData.usePersp3D = true;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) { noteMath(noteData, lane, 0, pf); }
	override function reset() { super.reset(); currentValue = 1.0; }
}

class ExpandModifier extends Modifier {
	var _speedSub:ModifierSubValue;
	override function setupSubValues() { subValues.set('speed', _speedSub = new ModifierSubValue(3.0)); }
	override function noteDistMath(noteDist:Float, lane:Int, curPos:Float, pf:Int) {
		var mult:Float = FlxMath.remapToRange(FlxMath.fastCos(Conductor.songPosition * 0.001 * _speedSub.value), -1.0, 1.0, 0.75, 1.75);
		return noteDist * FlxMath.lerp(1.0, mult, currentValue);
	}
}

class CenteredModifier extends Modifier {
	var _bothSub:ModifierSubValue;
	override function setupSubValues() { subValues.set('both', _bothSub = new ModifierSubValue(0.0)); }

	override function noteDistMath(noteDist:Float, lane:Int, curPos:Float, pf:Int) {
		if (_bothSub.value != 0 && lane % 2 == 1)
			return noteDist * (1.0 - _bothSub.value * 2.0);
		return noteDist;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var centerShift:Float = isDownscroll() ? -260.0 : 260.0;
		noteData.y += centerShift * currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class RandomVanishModifier extends Modifier {
	var _offsetSub:ModifierSubValue;
	override function setupSubValues() { subValues.set('offset', _offsetSub = new ModifierSubValue(240.0)); }
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var dist:Float = Math.abs(Math.abs(curPos) - _offsetSub.value);
		if (dist < 160.0) {
			var fade:Float = FlxMath.bound(FlxMath.remapToRange(dist, 80.0, 160.0, 1.0, 0.0), 0.0, 1.0);
			noteData.alpha *= Math.max(0.0, 1.0 - fade * currentValue);
		}
	}
}

class RandomSpeedModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var h:Float = Math.abs(Math.sin(noteData.strumTime * 0.0137 + lane * 17.31) * 43758.5453);
		var frac:Float = h - Math.floor(h);
		var mult:Float = 1.0 + frac * currentValue;
		noteData.y += curPos * (mult - 1.0) * (noteData.noteDist / 0.45);
	}
}

class LaneStepZModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var colInSide:Int = lane % NoteMovement.keyCount;
		var half:Float = (NoteMovement.keyCount - 1) * 0.5;
		noteData.z += (colInSide - half) * currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class ScaleModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 1.0;
		currentValue = 1.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.scaleX *= currentValue;
		noteData.scaleY *= currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.scaleX *= currentValue;
		noteData.scaleY *= currentValue;
	}
}

class ScaleXModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 1.0;
		currentValue = 1.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.scaleX *= currentValue;

	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.scaleX *= currentValue;

	}
}

class ScaleYModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 1.0;
		currentValue = 1.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {

		noteData.scaleY *= currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {

		noteData.scaleY *= currentValue;
	}
}

class SpeedModifier extends Modifier {
	var segT:Array<Float> = [];
	var segS:Array<Float> = [];
	var segC:Array<Float> = [];

	override function setupSubValues() { baseValue = 1.0; currentValue = 1.0; }

	override function reset() {
		super.reset();
		baseValue = 1.0;
		segT.resize(0); segS.resize(0); segC.resize(0);
	}

	public function addSegment(timeMs:Float, speed:Float) {
		if (Math.isNaN(timeMs) || Math.isNaN(speed)) return;
		var n = segT.length;
		if (n == 0) { segT.push(0); segS.push(1.0); segC.push(0); n = 1; }
		if (timeMs <= segT[n - 1]) { segS[n - 1] = speed; return; }
		segC.push(segC[n - 1] + (timeMs - segT[n - 1]) * segS[n - 1]);
		segT.push(timeMs); segS.push(speed);
		if (n >= 1) baseValue = -999999.0;
	}

	inline function integrateTime(t:Float):Float {
		var lo = 0; var hi = segT.length - 1;
		while (lo < hi) {
			var mid = (lo + hi + 1) >> 1;
			if (t >= segT[mid]) lo = mid else hi = mid - 1;
		}
		return segC[lo] + (t - segT[lo]) * segS[lo];
	}

	override function curPosMath(lane:Int, curPos:Float, pf:Int) {
		if (segT.length <= 1) return curPos * currentValue;
		var sp = (renderer != null && renderer.currentNoteSpeed > 0) ? renderer.currentNoteSpeed : 1.0;
		var songPos = Conductor.songPosition;
		return (integrateTime(songPos) - integrateTime(songPos - (curPos / sp))) * sp;
	}
}

class PerlinModifier extends Modifier {
	#if hxnoise
	var _perlin:Perlin = new Perlin();
	#end

	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(0.2));
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));
		subValues.set('z', new ModifierSubValue(0.0));
		subValues.set('angle', new ModifierSubValue(0.0));
	}

	inline function getP(t:Float, side:Float, axis:Int):Float {
		#if hxnoise
		var p = switch (axis) {
			case 1: _perlin.perlin(side, t, side);
			case 2: _perlin.perlin(side, side, t);
			case 3: _perlin.perlin(t, side, side);
			default: _perlin.perlin(t, side, t);
		};
		return (-0.5 + p) * currentValue;
		#else
		return 0.25 * Math.sin(t * 1.7) * Math.cos(t * 0.9 + side + axis) * currentValue;
		#end
	}

	inline function perlinAng(lane:Int):Float {
		var t = Conductor.songPosition * 0.001 * subValues.get('speed').value * 0.5;
		var side = (lane < NoteMovement.keyCount) ? 0.0 : 4.0;
		return getP(t, side, 4) * subValues.get('angle').value;
	}

	override function getIncomingAngle(lane:Int, curPos:Float, pf:Int):Array<Float> {
		var ang = perlinAng(lane);
		return [0, -ang];
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		var t = Conductor.songPosition * 0.001 * subValues.get('speed').value * 0.5;
		var side = (lane < NoteMovement.keyCount) ? 0.0 : 4.0;
		noteData.x += getP(t, side, 1) * subValues.get('x').value;
		noteData.y += getP(t, side, 2) * subValues.get('y').value;
		noteData.z += getP(t, side, 3) * subValues.get('z').value;
		var pAng = getP(t, side, 4) * subValues.get('angle').value;
		noteData.angleZ += isDownscroll() ? pAng : -pAng;
		if (pAng != 0) {
			var ls = lane % NoteMovement.keyCount;
			var half = NoteMovement.keyCount * 0.5;
			var dist = (ls < half ? (ls + 1 - half - 0.5) : (ls - half + 0.5)) * NoteMovement.arrowSize;
			var q = SimpleQuaternion.fromEuler(90.0, 0.0, isDownscroll() ? pAng : -pAng);
			noteData.x += (q.x - 1.0) * dist;
			noteData.y += q.y * dist;
			noteData.z += q.z * dist;
		}
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class StealthModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.alpha *= 1 - currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class NoteStealthModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.alpha *= 1 - currentValue;
	}
}

class InvertModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += NoteMovement.arrowSizes[lane] * (lane % 2 == 0 ? 1 : -1) * currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class FlipModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var nd = lane % NoteMovement.keyCount;
		var newPos = FlxMath.remapToRange(nd, 0, NoteMovement.keyCount, NoteMovement.keyCount, -NoteMovement.keyCount);
		noteData.x += NoteMovement.arrowSizes[lane] * newPos * currentValue;
		noteData.x -= NoteMovement.arrowSizes[lane] * currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class MiniModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 1.0;
		currentValue = 1.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var col = (lane % NoteMovement.keyCount);
		var daswitch = isDownscroll() ? -1 : 1;

		var midFix = isMiddlescroll();



		noteData.scaleX *= currentValue;
		noteData.scaleY *= currentValue;
		noteData.x -= ((NoteMovement.arrowSizes[lane] / 2) * (noteData.scaleX - NoteMovement.defaultScale[lane]));
		noteData.y += daswitch * ((NoteMovement.arrowSizes[lane] / 2) * (noteData.scaleY - NoteMovement.defaultScale[lane]));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class ShrinkModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var scaleMult = 1 + (curPos * 0.001 * currentValue);
		noteData.scaleX *= scaleMult;
		noteData.scaleY *= scaleMult;
	}
}

class BeatXModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += currentValue * getShift(noteData, lane, curPos, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}

	public static function getShift(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int):Float {
		var fAccelTime = 0.2;
		var fTotalTime = 0.5;

		/* If the song is really fast, slow down the rate, but speed up the
		 * acceleration to compensate or it'll look weird. */
		// var fBPM = Conductor.bpm * 60;
		// var fDiv = Math.max(1.0, Math.floor( fBPM / 150.0 ));
		// fAccelTime /= fDiv;
		// fTotalTime /= fDiv;

		/* offset by VisualDelayEffect seconds */
		var fBeat = Modifier.beat + fAccelTime;
		// fBeat /= fDiv;

		var bEvenBeat = (Math.floor(fBeat) % 2) != 0;

		/* -100.2 -> -0.2 -> 0.2 */
		if (fBeat < 0)
			return 0;

		fBeat -= Math.floor(fBeat);
		fBeat += 1;
		fBeat -= Math.floor(fBeat);

		if (fBeat >= fTotalTime)
			return 0;

		var fAmount:Float;
		if (fBeat < fAccelTime) {
			fAmount = FlxMath.remapToRange(fBeat, 0.0, fAccelTime, 0.0, 1.0);
			fAmount *= fAmount;
		} else
			/* fBeat < fTotalTime */ {
			fAmount = FlxMath.remapToRange(fBeat, fAccelTime, fTotalTime, 1.0, 0.0);
			fAmount = 1 - (1 - fAmount) * (1 - fAmount);
		}

		if (bEvenBeat)
			fAmount *= -1;

		var fShift = 20.0 * fAmount * Math.sin((curPos * 0.01) + (Math.PI / 2.0));
		return fShift;
	}
}

class BeatYModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += currentValue * BeatXModifier.getShift(noteData, lane, curPos, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class BeatZModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += currentValue * BeatXModifier.getShift(noteData, lane, curPos, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class BounceXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += currentValue * NoteMovement.arrowSizes[lane] * Math.abs(Math.sin(curPos * 0.005 * (subValues.get('speed').value * states.PlayState.songMultiplier)));
	}
}

class BounceYModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var daswitch = isDownscroll() ? -1 : 1;
		noteData.y += (currentValue * daswitch) * NoteMovement.arrowSizes[lane] * Math.abs(Math.sin(curPos * 0.005 * (subValues.get('speed').value * states.PlayState.songMultiplier)));
	}
}

class BounceZModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += currentValue * NoteMovement.arrowSizes[lane] * Math.abs(Math.sin(curPos * 0.005 * (subValues.get('speed').value * states.PlayState.songMultiplier)));
	}
}

class StrumBounceXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('amplitude', new ModifierSubValue(45));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.x += Math.abs(Math.sin(Modifier.beat * 3 * (subValues.get('speed').value * states.PlayState.songMultiplier))) * subValues.get('amplitude').value;
	}
}

class StrumBounceYModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('amplitude', new ModifierSubValue(45));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.y -= Math.abs(Math.sin(Modifier.beat * 3 * (subValues.get('speed').value * states.PlayState.songMultiplier))) * subValues.get('amplitude').value;
	}
}

class StrumBounceZModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('amplitude', new ModifierSubValue(45));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.z += Math.abs(Math.sin(Modifier.beat * 3 * (subValues.get('speed').value * states.PlayState.songMultiplier))) * subValues.get('amplitude').value;
	}
}

class HopModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		var val = currentValue * (Note.swagWidth / 2);
		noteData.x += val * Math.sin((cast(FlxG.state, states.MusicBeatState).curDecStep / Conductor.timeScale[1]) * Math.PI) - val * 0.5;
		noteData.y -= val * 0.5 * Math.abs(Math.cos((cast(FlxG.state, states.MusicBeatState).curDecStep / Conductor.timeScale[1]) * Math.PI))
			- val * 0.25;
	}
}

class EaseCurveModifier extends Modifier {
	public var easeFunc = FlxEase.linear;

	public function setEase(ease:String) {
		easeFunc = ModchartUtil.getFlxEaseByString(ease);
	}
}

class EaseCurveXModifier extends EaseCurveModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += (easeFunc(curPos * 0.01) * currentValue * 0.2);
	}
}

class EaseCurveYModifier extends EaseCurveModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += (easeFunc(curPos * 0.01) * currentValue * 0.2);
	}
}

class EaseCurveZModifier extends EaseCurveModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += (easeFunc(curPos * 0.01) * currentValue * 0.2);
	}
}

class EaseCurveAngleModifier extends EaseCurveModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleZ += (easeFunc(curPos * 0.01) * currentValue * 0.2);
	}
}

class InvertSineModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += Math.sin(0 + (curPos * 0.004)) * (NoteMovement.arrowSizes[lane] * (lane % 2 == 0 ? 1 : -1) * currentValue * 0.5);
	}
}

class BoostModifier extends Modifier {
	override function curPosMath(lane:Int, curPos:Float, pf:Int) {
		var yOffset:Float = 0;

		var speed = renderer.getCorrectScrollSpeed();

		var fYOffset = -curPos / speed;
		var fEffectHeight = FlxG.height;
		var fNewYOffset = fYOffset * 1.5 / ((fYOffset + fEffectHeight / 1.2) / fEffectHeight);
		var fBrakeYAdjust = currentValue * (fNewYOffset - fYOffset);
		fBrakeYAdjust = FlxMath.bound(fBrakeYAdjust, -400, 400); // clamp

		yOffset -= fBrakeYAdjust * speed;

		return curPos + yOffset;
	}
}

class BrakeModifier extends Modifier {
	override function curPosMath(lane:Int, curPos:Float, pf:Int) {
		var yOffset:Float = 0;

		var speed = renderer.getCorrectScrollSpeed();

		var fYOffset = -curPos / speed;
		var fEffectHeight = FlxG.height;
		var fScale = FlxMath.remapToRange(fYOffset, 0, fEffectHeight, 0, 1); // scale
		var fNewYOffset = fYOffset * fScale;
		var fBrakeYAdjust = currentValue * (fNewYOffset - fYOffset);
		fBrakeYAdjust = FlxMath.bound(fBrakeYAdjust, -400, 400); // clamp

		yOffset -= fBrakeYAdjust * speed;

		return curPos + yOffset;
	}
}

class BoomerangModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var scrollSwitch = isDownscroll() ? 1 : -1;

		noteData.y += (Math.sin((curPos / -700)) * 400 + (curPos / 3.5)) * scrollSwitch * (-currentValue);
		noteData.alpha *= FlxMath.bound(1 - (curPos / -600 - 3.5), 0, 1);
	}

	override function curPosMath(lane:Int, curPos:Float, pf:Int) {
		return curPos * 0.75;
	}
}

class WaveingModifier extends Modifier {
	override function curPosMath(lane:Int, curPos:Float, pf:Int):Float {
		var maxAmp:Float = 120.0;
		var amp:Float = flixel.math.FlxMath.bound(60.0 * currentValue, -maxAmp, maxAmp);
		return curPos + (Math.sin(curPos * 0.005) * amp);
	}
}

class SustainTrapezoidModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 1.0;
		subValues.set('invert', new ModifierSubValue(0.0));
		subValues.set('taper', new ModifierSubValue(0.4));
	}

	override public function getNotePath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (currentValue != baseValue || hasActiveSubValues()) {
			noteMath(noteData, lane, curPos, pf);
		}
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (currentValue == 0.0 && !hasActiveSubValues()) return;

		var daNote = (renderer != null && renderer.notes != null && noteData.index >= 0 && noteData.index < renderer.notes.members.length) ? renderer.notes.members[noteData.index] : null;
		if (daNote == null || !daNote.isSustainNote) return;

		var animName:String = (daNote.animation != null && daNote.animation.curAnim != null) ? daNote.animation.curAnim.name : "";
		var isHoldEnd:Bool = animName.endsWith("end");

		var pieceDuration:Float = SustainRenderer.getNoteSustainDuration(daNote);
		if (isHoldEnd) {
			var baseScale:Float = NoteMovement.defaultScale.length > lane ? NoteMovement.defaultScale[lane] : 0.7;
			var capHeight:Float = daNote.frameHeight * baseScale;
			var speedFactor:Float = daNote.speed * 0.45;
			var capDuration:Float = (speedFactor > 0.001) ? (capHeight / speedFactor) : pieceDuration;
			if (capDuration < pieceDuration)
				pieceDuration = capDuration;
		}

		var songSpeed:Float = daNote.speed;
		var totalDelta:Float = pieceDuration * songSpeed;
		if (totalDelta <= 0.001) return;

		var baseCurPos:Float = renderer.getNoteCurPos(noteData.index, 0);
		if ((daNote.wasGoodHit || (daNote.prevNote != null && daNote.prevNote.wasGoodHit)) && baseCurPos >= 0)
			baseCurPos = 0;

		var deltaCurPos:Float = baseCurPos - curPos;
		var progress:Float = flixel.math.FlxMath.bound(deltaCurPos / totalDelta, 0.0, 1.0);

		var taperRatio:Float = subValues.exists('taper') ? subValues.get('taper').value : 0.4;
		var invertTaper:Bool = subValues.exists('invert') ? (subValues.get('invert').value > 0.5) : false;

		var isDown:Bool = isDownscroll();
		var topIsNarrow:Bool = !invertTaper;
		var baseIsNarrow:Bool = isDown ? !topIsNarrow : topIsNarrow;

		var narrowScale:Float = flixel.math.FlxMath.lerp(1.0, taperRatio, Math.abs(currentValue));
		var wideScale:Float = 1.0;

		var startScale:Float = baseIsNarrow ? narrowScale : wideScale;
		var endScale:Float = baseIsNarrow ? wideScale : narrowScale;

		var targetScale:Float = flixel.math.FlxMath.lerp(startScale, endScale, progress);

		noteData.scaleX *= targetScale;
	}
}


class SustainConnectModifier extends Modifier {
	public static var currentInstance:SustainConnectModifier = null;

	static var _lastFrame:Int = -1;
	static var _lastSongPos:Float = -999999;
	static var _outgoingLanes:Map<String, Int> = new Map<String, Int>();
	static var _outgoingTargetTimes:Map<String, Float> = new Map<String, Float>();
	static var _incomingHeads:Map<String, Bool> = new Map<String, Bool>();
	static var _incomingSourceLanes:Map<String, Int> = new Map<String, Int>();
	static var _incomingParents:Map<String, Int> = new Map<String, Int>();

	public function new(tag:String, ?type:ModifierType = ALL, ?playfield:Int = -1) {
		super(tag, type, playfield);
		currentInstance = this;
		currentValue = 0.0;
		baseValue = 0.0;
	}

	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 0.0;
		var sub = new ModifierSubValue(65.0);
		sub.baseValue = 65.0;
		subValues.set('tolerance', sub);
	}

	override public function hasActiveSubValues():Bool {
		return Math.abs(currentValue) > 0.001;
	}

	public static inline function getConnectValue():Float {
		return (currentInstance != null) ? currentInstance.currentValue : 0.0;
	}

	public static inline function checkRebuild(r:PlayfieldRenderer):Void {
		var curTicks:Int = (flixel.FlxG.game != null) ? flixel.FlxG.game.ticks : 0;
		var curSongPos:Float = game.Conductor.songPosition;
		if (curSongPos < _lastSongPos - 500) {
			clearConnections();
		}
		if (r != null && (_lastFrame != curTicks || Math.abs(_lastSongPos - curSongPos) > 1.0))
			rebuildFrameConnections(r);
	}

	public static function clearConnections():Void {
		_outgoingLanes.clear();
		_outgoingTargetTimes.clear();
		_incomingHeads.clear();
		_incomingSourceLanes.clear();
		_incomingParents.clear();
		_lastSongPos = -999999;
		_lastFrame = -1;
	}

	override public function getStrumPath(noteData:NotePositionData, lane:Int, pf:Int) {
		if (Math.abs(currentValue) > 0.001) checkRebuild(renderer);
	}

	override public function getNotePath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (Math.abs(currentValue) > 0.001) {
			checkRebuild(renderer);
			noteMath(noteData, lane, curPos, pf);
		}
	}

	public static inline function noteKey(n:Dynamic):String {
		return (n == null) ? "" : (Math.round(n.strumTime) + "_" + getNoteLane(n) + "_" + (n.isSustainNote == true ? "s" : "n"));
	}

	public static inline function getParentNote(n:Dynamic):Dynamic {
		if (n == null) return null;
		if (Reflect.hasField(n, "parent") && Reflect.field(n, "parent") != null)
			return Reflect.field(n, "parent");
		var cur:Dynamic = n;
		var depth:Int = 0;
		while (cur != null && cur.isSustainNote == true && cur.prevNote != null && cur.prevNote != cur && depth < 200) {
			cur = cur.prevNote;
			depth++;
		}
		return cur;
	}

	public static inline function getNoteLane(n:Dynamic):Int {
		if (n == null) return 0;
		var raw:Int = (n.noteData != null) ? n.noteData : 0;
		var mp:Bool = (n.mustPress == true);
		var kc:Int = NoteMovement.keyCount;
		var baseData:Int = (raw >= kc && mp) ? (raw - kc) : (raw % kc);
		return mp ? (baseData + kc) : baseData;
	}

	public static inline function isFirstSustainSlice(daNote:Dynamic):Bool {
		if (daNote == null || !daNote.isSustainNote) return false;
		return (daNote.prevNote == null || !daNote.prevNote.isSustainNote);
	}

	public static function isHoldEndNote(daNote:Dynamic):Bool {
		if (daNote == null || !daNote.isSustainNote) return false;
		if (daNote.animation != null && daNote.animation.curAnim != null) {
			var animName:String = daNote.animation.curAnim.name;
			if (animName.endsWith("end")) return true;
		}
		if (daNote.sustains != null && daNote.sustains.length > 0) {
			var sArr:Array<Dynamic> = cast daNote.sustains;
			if (sArr[sArr.length - 1] == daNote) return true;
		}
		var p = getParentNote(daNote);
		if (p != null && p != daNote && p.sustains != null && p.sustains.length > 0) {
			var pArr:Array<Dynamic> = cast p.sustains;
			if (pArr[pArr.length - 1] == daNote) return true;
		}
		return false;
	}

	public static function getFirstSustainChild(head:Dynamic, allNotes:Array<Dynamic>):Dynamic {
		if (head == null) return null;
		if (head.sustains != null && (cast head.sustains:Array<Dynamic>).length > 0)
			return (cast head.sustains:Array<Dynamic>)[0];
		for (n in allNotes) {
			if (n != null && n.isSustainNote == true && (n.prevNote == head || getParentNote(n) == head))
				return n;
		}
		return null;
	}

	public static function isOutgoingConnected(daNote:Dynamic):Bool {
		if (daNote == null || Math.abs(getConnectValue()) <= 0.001) return false;
		if (currentInstance != null) checkRebuild(currentInstance.renderer);
		return _outgoingLanes.exists(noteKey(daNote));
	}

	public static function getOutgoingLane(daNote:Dynamic):Int {
		if (daNote == null) return -1;
		var key = noteKey(daNote);
		return _outgoingLanes.exists(key) ? _outgoingLanes.get(key) : -1;
	}

	public static function getOutgoingTargetTime(daNote:Dynamic):Float {
		if (daNote == null) return -1;
		var key = noteKey(daNote);
		return _outgoingTargetTimes.exists(key) ? _outgoingTargetTimes.get(key) : -1;
	}

	public static function isIncomingConnected(daNote:Dynamic):Bool {
		if (daNote == null || Math.abs(getConnectValue()) <= 0.001) return false;
		if (!daNote.isSustainNote || !isFirstSustainSlice(daNote)) return false;
		if (currentInstance != null) checkRebuild(currentInstance.renderer);
		var k = noteKey(daNote);
		if (_incomingSourceLanes.exists(k)) return true;
		var p = getParentNote(daNote);
		if (p != null && _incomingParents.exists(noteKey(p))) return true;
		return false;
	}

	public static function getIncomingSourceLane(daNote:Dynamic):Int {
		if (daNote == null) return -1;
		var k = noteKey(daNote);
		if (_incomingSourceLanes.exists(k)) return _incomingSourceLanes.get(k);
		var p = getParentNote(daNote);
		if (p != null && _incomingParents.exists(noteKey(p))) return _incomingParents.get(noteKey(p));
		return -1;
	}

	public static function rebuildFrameConnections(r:PlayfieldRenderer):Void {
		_lastFrame = (flixel.FlxG.game != null) ? flixel.FlxG.game.ticks : 0;
		_lastSongPos = game.Conductor.songPosition;

		if (r == null) return;

		var allNotesMap:Map<Dynamic, Bool> = new Map<Dynamic, Bool>();
		var allNotes:Array<Dynamic> = [];

		inline function addNotes(list:Array<Dynamic>) {
			if (list != null) {
				for (n in list) {
					if (n != null && !allNotesMap.exists(n)) {
						allNotesMap.set(n, true);
						allNotes.push(n);
					}
				}
			}
		}

		if (r.notes != null) addNotes(r.notes.members);
		if (r.instance != null) {
			if (Reflect.hasField(r.instance, "loadedNotes")) addNotes(Reflect.field(r.instance, "loadedNotes"));
			if (Reflect.hasField(r.instance, "unspawnNotes")) addNotes(Reflect.field(r.instance, "unspawnNotes"));
		}

		if (allNotes.length == 0) return;

		var tol:Float = (currentInstance != null && currentInstance.subValues.exists('tolerance')) ? currentInstance.subValues.get('tolerance').value : 65.0;

		var nonTails:Map<Dynamic, Bool> = new Map<Dynamic, Bool>();
		for (n in allNotes) {
			if (n != null && n.isSustainNote == true && n.prevNote != null && n.prevNote.isSustainNote == true)
				nonTails.set(n.prevNote, true);
		}

		var outTails:Array<Dynamic> = [];
		var inHeads:Array<Dynamic> = [];

		for (n in allNotes) {
			if (n == null) continue;
			if (n.isSustainNote == true) {
				if (isHoldEndNote(n) || !nonTails.exists(n))
					outTails.push(n);
			} else if (n.sustainLength > 10.0 || (n.sustains != null && (cast n.sustains:Array<Dynamic>).length > 0)) {
				inHeads.push(n);
			}
		}

		if (outTails.length == 0 || inHeads.length == 0) return;

		var keyCount:Int = NoteMovement.keyCount;
		var pairs:Array<{outNote:Dynamic, inHead:Dynamic, laneDist:Int, timeDiff:Float}> = [];

		for (outNote in outTails) {
			var outK = noteKey(outNote);
			if (_outgoingLanes.exists(outK)) continue;

			var laneA:Int = getNoteLane(outNote);
			var isPlayerA:Bool = (laneA >= keyCount);
			var pA = getParentNote(outNote);
			var holdEnd:Float = (pA != null && pA.sustainLength > 0) ? (pA.strumTime + pA.sustainLength) : (outNote.strumTime + SustainRenderer.getNoteSustainDuration(outNote));

			for (inHead in inHeads) {
				var inK = noteKey(inHead);
				if (_incomingHeads.exists(inK)) continue;

				var laneB:Int = getNoteLane(inHead);
				if (isPlayerA != (laneB >= keyCount) || laneA == laneB) continue;

				var diff:Float = inHead.strumTime - holdEnd;
				if (diff < -15.0 || diff > tol) continue;

				pairs.push({
					outNote: outNote,
					inHead: inHead,
					laneDist: Std.int(Math.abs(laneB - laneA)),
					timeDiff: Math.abs(diff)
				});
			}
		}

		if (pairs.length == 0) return;

		pairs.sort(function(a, b) {
			if (Math.abs(a.timeDiff - b.timeDiff) > 1.0)
				return (a.timeDiff < b.timeDiff) ? -1 : 1;
			return (a.laneDist < b.laneDist) ? -1 : 1;
		});

		for (p in pairs) {
			var outK = noteKey(p.outNote);
			var inK = noteKey(p.inHead);
			if (_outgoingLanes.exists(outK) || _incomingHeads.exists(inK)) continue;

			var lA = getNoteLane(p.outNote);
			var lB = getNoteLane(p.inHead);
			_outgoingLanes.set(outK, lB);
			_outgoingTargetTimes.set(outK, p.inHead.strumTime);
			_incomingHeads.set(inK, true);
			_incomingParents.set(inK, lA);

			var firstSus = getFirstSustainChild(p.inHead, allNotes);
			if (firstSus != null) {
				_incomingSourceLanes.set(noteKey(firstSus), lA);
			}
		}
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (Math.abs(currentValue) <= 0.001) return;

		var daNote = (renderer != null && renderer.notes != null && noteData.index >= 0 && noteData.index < renderer.notes.members.length) ? renderer.notes.members[noteData.index] : null;
		if (daNote == null) return;

		// Hide head arrow of incoming hold note (seamless ribbon like SAU)
		if (!daNote.isSustainNote && _incomingHeads.exists(noteKey(daNote))) {
			noteData.alpha = 0.0;
			noteData.scaleX = 0.0;
			noteData.scaleY = 0.0;
			noteData.x = -9999;
			noteData.y = -9999;
			daNote.visible = false;
		}
	}

	override public function reset() {
		baseValue = 0.0;
		currentValue = 0.0;
		for (subMod in subValues)
			subMod.value = subMod.baseValue;
		clearConnections();
	}
}
class JumpModifier extends Modifier // custom thingy i made
{
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		var beatVal = Modifier.beat - Math.floor(Modifier.beat); // should give decimal

		var scrollSwitch = isDownscroll() ? -1 : 1;

		noteData.y += (beatVal * (Conductor.stepCrochet * currentValue)) * renderer.getCorrectScrollSpeed() * 0.45 * scrollSwitch;
	}
}

class WaveXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.x += 260 * currentValue * Math.sin(((Conductor.songPosition) * ((subValues.get('speed').value * states.PlayState.songMultiplier)) * 0.0008) + (lane / 4)) * 0.2;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class WaveYModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.y += 260 * currentValue * Math.sin(((Conductor.songPosition) * ((subValues.get('speed').value * states.PlayState.songMultiplier)) * 0.0008) + (lane / 4)) * 0.2;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class WaveZModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.z += 260 * currentValue * Math.sin(((Conductor.songPosition) * ((subValues.get('speed').value * states.PlayState.songMultiplier)) * 0.0008) + (lane / 4)) * 0.2;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class TimeStopModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('stop', new ModifierSubValue(0.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('continue', new ModifierSubValue(0.0));
	}

	override function curPosMath(lane:Int, curPos:Float, pf:Int) {
		if (curPos <= (subValues.get('stop').value * -1000)) {
			curPos = (subValues.get('stop').value * -1000) + (curPos * ((subValues.get('speed').value * states.PlayState.songMultiplier) / 100));
		}
		return curPos;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (curPos <= (subValues.get('stop').value * -1000)) {
			curPos = (subValues.get('stop').value * -1000) + (curPos * ((subValues.get('speed').value * states.PlayState.songMultiplier) / 100));
		} else if (curPos <= (subValues.get('continue').value * -100)) {
		} else {
			// yep, nothing here lmao
		}
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class StrumAngleModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var multiply = isDownscroll() ? 1 : -1;
		noteData.angleZ += (currentValue * multiply);
		var laneShit = lane % NoteMovement.keyCount;
		var offsetThing = 0.5;
		var halfKeyCount = NoteMovement.keyCount / 2;
		if (lane < halfKeyCount) {
			offsetThing = -0.5;
			laneShit = lane + 1;
		}
		var distFromCenter = ((laneShit) - halfKeyCount) + offsetThing;
		noteData.x += -distFromCenter * NoteMovement.arrowSize;

		var q = SimpleQuaternion.fromEuler(90, 0, (currentValue * multiply)); // i think this is the right order???
		noteData.x += q.x * distFromCenter * NoteMovement.arrowSize;
		noteData.y += q.y * distFromCenter * NoteMovement.arrowSize;
		noteData.z += q.z * distFromCenter * NoteMovement.arrowSize;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {

		noteMath(noteData, lane, 0, pf);
	}

	override function incomingAngleMath(lane:Int, curPos:Float, pf:Int) {
		return [0, currentValue * -1];
	}

	override function reset() {
		super.reset();
		currentValue = 0; // the code that stop the mod from running gets confused when it resets in the editor i guess??
	}
}

class JumpTargetModifier extends Modifier {
	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		var beatVal = Modifier.beat - Math.floor(Modifier.beat); // should give decimal

		var scrollSwitch = isDownscroll() ? -1 : 1;

		noteData.y += (beatVal * (Conductor.stepCrochet * currentValue)) * renderer.getCorrectScrollSpeed() * 0.45 * scrollSwitch;
	}
}

class JumpNotesModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var beatVal = Modifier.beat - Math.floor(Modifier.beat); // should give decimal

		var scrollSwitch = isDownscroll() ? -1 : 1;

		noteData.y += (beatVal * (Conductor.stepCrochet * currentValue)) * renderer.getCorrectScrollSpeed() * 0.45 * scrollSwitch;
	}
}

class LaneStealthModifier extends Modifier {
	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.alpha *= 1 - currentValue;
	}
}

class EaseXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += currentValue * (Math.cos(((Conductor.songPosition * 0.001) +
			((lane % NoteMovement.keyCount) * 0.2) * (10 / FlxG.height)) * (subValues.get('speed')
			.value * 0.2)) * Note.swagWidth * 0.5);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class EaseYModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += currentValue * (Math.cos(((Conductor.songPosition * 0.001) +
			((lane % NoteMovement.keyCount) * 0.2) * (10 / FlxG.height)) * (subValues.get('speed')
			.value * 0.2)) * Note.swagWidth * 0.5);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class EaseZModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += currentValue * (Math.cos(((Conductor.songPosition * 0.001) +
			((lane % NoteMovement.keyCount) * 0.2) * (10 / FlxG.height)) * (subValues.get('speed')
			.value * 0.2)) * Note.swagWidth * 0.5);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class XMModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var daswitch = 0;
		if (instance != null && (FlxG.state is ModchartEditorState ? cast(FlxG.state, ModchartEditorState).check_middlescroll.checked : isMiddlescroll()))
			daswitch = 1;
		noteData.x += currentValue * daswitch;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class YDModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var daswitch = isDownscroll() ? -1 : 1;
		noteData.y += currentValue * daswitch;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class SuddenModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('offset', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (curPos <= (subValues.get('offset').value * -100) && curPos >= ((subValues.get('offset').value * -100) - 200)) {
			var hmult = -(curPos - (subValues.get('offset').value * -100)) / 200;
			noteData.alpha *= (1 - hmult) * currentValue;
		} else if (curPos < ((subValues.get('offset').value * -100) - 100)) {
			noteData.alpha *= (1 - currentValue);
		}
	}
}

class HiddenModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('offset', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (curPos > ((subValues.get('offset').value * -100) - 100)) {
			var hmult = (curPos - (subValues.get('offset').value * -100)) / 200;
			noteData.alpha *= (1 - hmult);
		}
	}
}

class VanishModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('offsetIn', new ModifierSubValue(1.0));
		subValues.set('offsetOut', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (curPos <= (subValues.get('offsetOut').value * -100) && curPos >= ((subValues.get('offsetOut').value * -100) - 200)) {
			var hmult = -(curPos - (subValues.get('offsetOut').value * -100)) / 200;
			noteData.alpha *= (1 - hmult) * currentValue;
		} else if (curPos > ((subValues.get('offsetIn').value * -100) - 100)) {
			var hmult = (curPos - (subValues.get('offsetIn').value * -100)) / 200;
			noteData.alpha *= (1 - hmult);
		} else if (curPos < ((subValues.get('offsetOut').value * -100) - 100)) {
			noteData.alpha *= (1 - currentValue);
		}
	}
}

class SkewModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 1.0;
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));
		subValues.set('xDmod', new ModifierSubValue(0.0));
		subValues.set('yDmod', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var daswitch = isDownscroll() ? 1 : -1;

		noteData.skewX += subValues.get('x').value * daswitch;
		noteData.skewY += subValues.get('y').value * daswitch;

		noteData.skewX += subValues.get('xDmod').value * daswitch;
		noteData.skewY += subValues.get('yDmod').value * daswitch;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}

	override function reset() {
		super.reset();
		baseValue = 0.0;
		currentValue = 1.0;
	}
}

class SkewXModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var daswitch = isDownscroll() ? 1 : -1;
		noteData.skewX += currentValue * daswitch;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class SkewYModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var daswitch = isDownscroll() ? 1 : -1;
		noteData.skewY += currentValue * daswitch;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class DizzyModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleZ += currentValue * curPos;
	}
}

class NotesModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 1.0;
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));
		subValues.set('yD', new ModifierSubValue(0.0));
		subValues.set('angle', new ModifierSubValue(0.0));
		subValues.set('z', new ModifierSubValue(0.0));
		subValues.set('skewx', new ModifierSubValue(0.0));
		subValues.set('skewy', new ModifierSubValue(0.0));
		subValues.set('invert', new ModifierSubValue(0.0));
		subValues.set('flip', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var daswitch = isDownscroll() ? -1 : 1;

		noteData.x += subValues.get('x').value;
		noteData.y += subValues.get('y').value;
		noteData.y += subValues.get('yD').value * daswitch;
		noteData.angleZ += subValues.get('angle').value;
		noteData.z += subValues.get('z').value;
		noteData.skewX += subValues.get('skewx').value * -daswitch;
		noteData.skewY += subValues.get('skewy').value * -daswitch;

		noteData.x += NoteMovement.arrowSizes[lane] * (lane % 2 == 0 ? 1 : -1) * subValues.get('invert').value;

		var nd = lane % NoteMovement.keyCount;
		var newPos = FlxMath.remapToRange(nd, 0, NoteMovement.keyCount, NoteMovement.keyCount, -NoteMovement.keyCount);
		noteData.x += NoteMovement.arrowSizes[lane] * newPos * subValues.get('flip').value;
		noteData.x -= NoteMovement.arrowSizes[lane] * subValues.get('flip').value;
	}

	override function reset() {
		super.reset();
		baseValue = 0.0;
		currentValue = 1.0;
	}
}

class LanesModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 1.0;
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));
		subValues.set('yD', new ModifierSubValue(0.0));
		subValues.set('angle', new ModifierSubValue(0.0));
		subValues.set('z', new ModifierSubValue(0.0));
		subValues.set('skewx', new ModifierSubValue(0.0));
		subValues.set('skewy', new ModifierSubValue(0.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		var daswitch = isDownscroll() ? -1 : 1;

		noteData.x += subValues.get('x').value;
		noteData.y += subValues.get('y').value;
		noteData.y += subValues.get('yD').value * daswitch;
		noteData.angleZ += subValues.get('angle').value;
		noteData.z += subValues.get('z').value;
		noteData.skewX += subValues.get('skewx').value * -daswitch;
		noteData.skewY += subValues.get('skewy').value * -daswitch;
	}

	override function reset() {
		super.reset();
		baseValue = 0.0;
		currentValue = 1.0;
	}
}

class StrumsModifier extends Modifier {
	override function setupSubValues() {
		baseValue = 0.0;
		currentValue = 1.0;
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));
		subValues.set('yD', new ModifierSubValue(0.0));
		subValues.set('angle', new ModifierSubValue(0.0));
		subValues.set('z', new ModifierSubValue(0.0));
		subValues.set('skewx', new ModifierSubValue(0.0));
		subValues.set('skewy', new ModifierSubValue(0.0));
		subValues.set('invert', new ModifierSubValue(0.0));
		subValues.set('flip', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var daswitch = isDownscroll() ? -1 : 1;

		noteData.x += subValues.get('x').value;
		noteData.y += subValues.get('y').value;
		noteData.y += subValues.get('yD').value * daswitch;
		noteData.angleZ += subValues.get('angle').value;
		noteData.z += subValues.get('z').value;
		noteData.skewX += subValues.get('skewx').value * -daswitch;
		noteData.skewY += subValues.get('skewy').value * -daswitch;

		noteData.x += NoteMovement.arrowSizes[lane] * (lane % 2 == 0 ? 1 : -1) * subValues.get('invert').value;

		var nd = lane % NoteMovement.keyCount;
		var newPos = FlxMath.remapToRange(nd, 0, NoteMovement.keyCount, NoteMovement.keyCount, -NoteMovement.keyCount);
		noteData.x += NoteMovement.arrowSizes[lane] * newPos * subValues.get('flip').value;
		noteData.x -= NoteMovement.arrowSizes[lane] * subValues.get('flip').value;
	}

	override function reset() {
		super.reset();
		baseValue = 0.0;
		currentValue = 1.0;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class TanDrunkXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(1.0));
		subValues.set('spacing', new ModifierSubValue(1.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('size', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += currentValue * (Math.tan(((Conductor.songPosition * (0.001 * subValues.get('period').value))
			+ ((lane % NoteMovement.keyCount) * 0.2)
			+ (curPos * (0.225 * subValues.get('offset')
				.value)) * ((subValues.get('spacing')
					.value * 10) / FlxG.height)) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2)) * Note.swagWidth * (0.5 * subValues.get('size').value));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class TanDrunkYModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(1.0));
		subValues.set('spacing', new ModifierSubValue(1.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('size', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += currentValue * (Math.tan(((Conductor.songPosition * (0.001 * subValues.get('period').value))
			+ ((lane % NoteMovement.keyCount) * 0.2)
			+ (curPos * (0.225 * subValues.get('offset')
				.value)) * ((subValues.get('spacing')
					.value * 10) / FlxG.height)) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2)) * Note.swagWidth * (0.5 * subValues.get('size').value));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class TanDrunkZModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(1.0));
		subValues.set('spacing', new ModifierSubValue(1.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('size', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += currentValue * (Math.tan(((Conductor.songPosition * (0.001 * subValues.get('period').value))
			+ ((lane % NoteMovement.keyCount) * 0.2)
			+ (curPos * (0.225 * subValues.get('offset')
				.value)) * ((subValues.get('spacing')
					.value * 10) / FlxG.height)) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2)) * Note.swagWidth * (0.5 * subValues.get('size').value));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class TanWaveXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.x += 260 * currentValue * Math.tan(((Conductor.songPosition) * ((subValues.get('speed').value * states.PlayState.songMultiplier)) * 0.0008) + (lane / 4)) * 0.2;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class TanWaveYModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.y += 260 * currentValue * Math.tan(((Conductor.songPosition) * ((subValues.get('speed').value * states.PlayState.songMultiplier)) * 0.0008) + (lane / 4)) * 0.2;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class TanWaveZModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.z += 260 * currentValue * Math.tan(((Conductor.songPosition) * ((subValues.get('speed').value * states.PlayState.songMultiplier)) * 0.0008) + (lane / 4)) * 0.2;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class BlinkModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.alpha *= (1 - (currentValue * Math.sin(((Conductor.songPosition * 0.001) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 10)))));
	}
}

class TwirlModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.scaleX *= (0 + (currentValue * Math.cos(((curPos * 0.001) * (5 * (subValues.get('speed').value * states.PlayState.songMultiplier))))));
	}
}

class RollModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.scaleY *= (0 + (currentValue * Math.cos(((curPos * 0.001) * (5 * (subValues.get('speed').value * states.PlayState.songMultiplier))))));
	}
}

class CosecantXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(1.0));
		subValues.set('spacing', new ModifierSubValue(1.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('size', new ModifierSubValue(1.0));
	}

	public static function cosecant(angle:Null<Float>):Float {
		return 1 / Math.sin(angle);
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += currentValue * (cosecant(((Conductor.songPosition * (0.001 * subValues.get('period').value))
			+ ((lane % NoteMovement.keyCount) * 0.2)
			+ (curPos * (0.225 * subValues.get('offset')
				.value)) * ((subValues.get('spacing')
					.value * 10) / FlxG.height)) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2)) * Note.swagWidth * (0.5 * subValues.get('size').value));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class CosecantYModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(1.0));
		subValues.set('spacing', new ModifierSubValue(1.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('size', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += currentValue * (CosecantXModifier.cosecant(((Conductor.songPosition * (0.001 * subValues.get('period').value))
			+ ((lane % NoteMovement.keyCount) * 0.2)
			+ (curPos * (0.225 * subValues.get('offset')
				.value)) * ((subValues.get('spacing')
					.value * 10) / FlxG.height)) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2)) * Note.swagWidth * (0.5 * subValues.get('size').value));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class CosecantZModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(1.0));
		subValues.set('spacing', new ModifierSubValue(1.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('size', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += currentValue * (CosecantXModifier.cosecant(((Conductor.songPosition * (0.001 * subValues.get('period').value))
			+ ((lane % NoteMovement.keyCount) * 0.2)
			+ (curPos * (0.225 * subValues.get('offset')
				.value)) * ((subValues.get('spacing')
					.value * 10) / FlxG.height)) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2)) * Note.swagWidth * (0.5 * subValues.get('size').value));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class WaveAngleModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.angleZ += 260 * currentValue * Math.sin(((Conductor.songPosition) * ((subValues.get('speed').value * states.PlayState.songMultiplier)) * 0.0008) + (lane / 4)) * 0.2;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class TanWaveAngleModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.angleZ += 260 * currentValue * Math.tan(((Conductor.songPosition) * ((subValues.get('speed').value * states.PlayState.songMultiplier)) * 0.0008) + (lane / 4)) * 0.2;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		strumMath(noteData, lane, pf);
	}
}

class DrunkAngleModifier extends DrunkXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleZ += drunkMath(noteData, lane, curPos, pf);
	}
}

class DrunkPitchModifier extends DrunkXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleX += drunkMath(noteData, lane, curPos, pf);
	}
}

class DrunkYawModifier extends DrunkXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleY += drunkMath(noteData, lane, curPos, pf);
	}
}

class TanDrunkAngleModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(1.0));
		subValues.set('spacing', new ModifierSubValue(1.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('size', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.angleZ += currentValue * (Math.tan(((Conductor.songPosition * (0.001 * subValues.get('period').value))
			+ ((lane % NoteMovement.keyCount) * 0.2)
			+ (curPos * (0.225 * subValues.get('offset')
				.value)) * ((subValues.get('spacing')
					.value * 10) / FlxG.height)) * ((subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2)) * Note.swagWidth * (0.5 * subValues.get('size').value));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf); // just reuse same thing
	}
}

class ShakyNotesModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += Math.sin(500)
			+ currentValue * (Math.cos(Conductor.songPosition * 4 * 0.2) + ((lane % NoteMovement.keyCount) * 0.2) - 0.002) * (Math.sin(100
				- (120 * (subValues.get('speed').value * states.PlayState.songMultiplier) * 0.4)));

		noteData.y += Math.sin(500)
			+ currentValue * (Math.cos(Conductor.songPosition * 8 * 0.2) + ((lane % NoteMovement.keyCount) * 0.2) - 0.002) * (Math.sin(100
				- (120 * (subValues.get('speed').value * states.PlayState.songMultiplier) * 0.4)));
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class ShakeNotesModifier extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var shake = Math.sin(Conductor.songPosition * 0.01 + curPos * 0.1) * currentValue * 10;
		noteData.x += shake;
		noteData.y += shake;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteMath(noteData, lane, 0, pf);
	}
}

class TordnadoModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		// thank you 4mbr0s3 & andromeda for the modifier lol -- LETS GOOOO FINALLY I FIGURED IT OUT
		var playerColumn = lane % NoteMovement.keyCount;
		var columnPhaseShift = playerColumn * Math.PI / 3;
		var phaseShift = (curPos / 135) * (subValues.get('speed').value * states.PlayState.songMultiplier) * 0.2;
		var returnReceptorToZeroOffsetX = (-Math.cos(-columnPhaseShift) + 1) / 2 * Note.swagWidth * 3;
		var offsetX = (-Math.cos((phaseShift - columnPhaseShift)) + 1) / 2 * Note.swagWidth * 3 - returnReceptorToZeroOffsetX;

		noteData.x += offsetX * currentValue;
	}
}

// troll engine modifiers ported

class ZigZagModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('offset', new ModifierSubValue(0.0));
		subValues.set('period', new ModifierSubValue(1.0));
	}

	inline public static function triangle(angle:Float) {
		var fAngle:Float = angle % (Math.PI * 2.0);
		if (fAngle < 0.0)
			fAngle += Math.PI * 2.0;

		var result:Float = fAngle / Math.PI;

		if (result < 0.5) {
			return 2.0 * result;
		} else if (result < 1.5) {
			return -2.0 * result + 2.0;
		} else {
			return 2.0 * result - 4.0;
		}
	}


	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var offset = subValues.get('offset').value;
		var period = subValues.get('period').value;
		var result:Float = 1;
		result = triangle((Math.PI * (1 / (period + 1)) * ((curPos + 100 * offset) / Note.swagWidth)));

		noteData.x += (currentValue * Note.swagWidth / 2) * result;
	}

	inline function mod(a:Float, b:Float):Float {
		return (a / b);
	}
}

class SquareModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('offset', new ModifierSubValue(0.0));
		subValues.set('period', new ModifierSubValue(1.0));
	}

	inline public static function square(angle:Float) {
		var fAngle = angle % (Math.PI * 2);

		return fAngle >= Math.PI ? -1.0 : 1.0;
	}

	inline public static function triangle(angle:Float) {
		var fAngle:Float = angle % (Math.PI * 2.0);
		if (fAngle < 0.0)
			fAngle += Math.PI * 2.0;

		var result:Float = fAngle / Math.PI;

		if (result < 0.5) {
			return 2.0 * result;
		} else if (result < 1.5) {
			return -2.0 * result + 2.0;
		} else {
			return 2.0 * result - 4.0;
		}
	}


	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var offset = subValues.get('offset').value;
		var period = subValues.get('period').value;
		var cum = (Math.PI * (curPos + offset) / (Note.swagWidth + (period * Note.swagWidth)));

		noteData.x += currentValue * Note.swagWidth / 2 * square(cum);
	}
}

class DigitalModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('steps', new ModifierSubValue(0.0));
		subValues.set('period', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(0.0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var steps = subValues.get('steps').value + 1;
		var period = subValues.get('period').value;
		var offset = subValues.get('offset').value;

		noteData.x += (currentValue * Note.swagWidth / 2) * Math.floor(0.5 + (steps * Math.sin(getDigitalAngle(curPos, offset, period)))) / steps;
	}

	inline function getDigitalAngle(yOffset:Float, offset:Float, period:Float) {
		return Math.PI * (yOffset + (1 * offset)) / (Note.swagWidth + (period * Note.swagWidth));
	}
}

class SawtoothModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('period', new ModifierSubValue(0));
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var period = subValues.get('period').value + 1;
		var p = (0.5 / period * curPos) / Note.swagWidth;

		noteData.x += (currentValue * Note.swagWidth) * (p - Math.floor(p));
	}
}



class WiggleXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(Math.PI * 3));
		subValues.set('holds', new ModifierSubValue(0));
	}

	inline function wiggleMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var extra:Float = 0;
		if (renderer != null && renderer.notes != null && noteData.index >= 0 && noteData.index < renderer.notes.members.length) {
			var n = renderer.notes.members[noteData.index];
			if (n != null && n.isSustainNote)
				extra = subValues.get('holds').value;
		}
		return Math.sin((curPos / FlxG.height) * subValues.get('speed')
			.value) * ((currentValue + extra) * 250);
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += wiggleMath(noteData, lane, curPos, pf);
	}


}

class WiggleYModifier extends WiggleXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += wiggleMath(noteData, lane, curPos, pf);
	}


}

class WiggleZModifier extends WiggleXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += wiggleMath(noteData, lane, curPos, pf);
	}


}
// OH MY FUCKING GOD, thanks to @noamlol for the code of this thing//
class ArrowPath extends Modifier {
	public var _path:List<TimeVector> = null;
	public var _pathDistance:Float = 0;
	private var _hasCustomPath:Null<Bool> = null;

	override public function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (_hasCustomPath == null) {
			#if PSYCH
			_hasCustomPath = Paths.fileExists("data/" + Paths.formatToSongPath(PlayState.SONG.song) + "/customMods/path.txt", TEXT);
			#elseif LEATHER
			_hasCustomPath = openfl.utils.Assets.exists(Paths.txt(PlayState.SONG.song.toLowerCase() + "/customMods/path"));
			#else
			_hasCustomPath = false;
			#end
		}
		if (_hasCustomPath)
		{
			var newPosition = executePath(0, curPos, lane, lane < 4 ? 0 : 1, new Vector4(noteData.x, noteData.y, noteData.z, 0));
			noteData.x = newPosition.x;
			noteData.y = newPosition.y;
			noteData.z = newPosition.z;
		}
	}

	override function setupSubValues() {
		subValues.set('x', new ModifierSubValue(0.0));
		subValues.set('y', new ModifierSubValue(0.0));
		currentValue = 1.0;
	}

	override function incomingAngleMath(lane:Int, curPos:Float, pf:Int) {
		return [subValues.get('x').value, subValues.get('y').value];
	}

	override function reset() {
		super.reset();
		currentValue = 1.0; // the code that stop the mod from running gets confused when it resets in the editor i guess??
	}

	public function loadPath() {
		var file = null;
		file = CoolUtil.coolTextFile(Paths #if PSYCH .modFolders #else .txt #end
			(#if PSYCH "data/" + #end PlayState.SONG.song.toLowerCase() + "/customMods/path" #if PSYCH + ".txt" #end));
		@:privateAccess
		var file2 = null;
		file2 = CoolUtil.coolTextFile(#if (PSYCH && PSYCHVERSION >= "0.7.3") Paths.getSharedPath #else Paths.getPreloadPath #end
			("data/" + PlayState.SONG.song.toLowerCase() + "/customMods/path.txt"));

		var filePath = null;
		if (file != null) {
			filePath = file;
		} else if (file2 != null) {
			filePath = file2;
		} else {
			return;
		}

		// trace(filePath);

		var path = new List<TimeVector>();
		var _g = 0;
		while (_g < filePath.length) {
			var line = filePath[_g];
			_g++;
			var coords = line.split(";");
			var vec = new TimeVector(Std.parseFloat(coords[0]), Std.parseFloat(coords[1]), Std.parseFloat(coords[2]), Std.parseFloat(coords[3]));
			vec.x *= 200;
			vec.y *= 200;
			vec.z *= 200;
			path.add(vec);
			// trace(coords);
		}
		_pathDistance = calculatePathDistances(path);
		_path = path;
	}

	public function calculatePathDistances(path:List<TimeVector>):Float {
		@:privateAccess
		var iterator_head = path.h;
		var val = iterator_head.item;
		iterator_head = iterator_head.next;
		var last = val;
		last.startDist = 0;
		var dist = 0.0;
		while (iterator_head != null) {
			var val = iterator_head.item;
			iterator_head = iterator_head.next;
			var current = val;
			var result = new Vector4();
			result.x = current.x - last.x;
			result.y = current.y - last.y;
			result.z = current.z - last.z;
			var differential = result;
			dist += Math.sqrt(differential.x * differential.x + differential.y * differential.y + differential.z * differential.z);
			current.startDist = dist;
			last.next = current;
			last.endDist = current.startDist;
			last = current;
		}
		return dist;
	}

	public function getPointAlongPath(distance:Float):TimeVector {
		@:privateAccess
		var _g_head = this._path.h;
		while (_g_head != null) {
			var val = _g_head.item;
			_g_head = _g_head.next;
			var vec = val;
			var Min = vec.startDist;
			var Max = vec.endDist;
			// looks like a FlxMath function could be that
			if ((Min == 0 || distance >= Min) && (Max == 0 || distance <= Max) && vec.next != null) {
				var ratio = distance - vec.startDist;
				var _this = vec.next;
				var result = new Vector4();
				result.x = _this.x - vec.x;
				result.y = _this.y - vec.y;
				result.z = _this.z - vec.z;
				var ratio1 = ratio / Math.sqrt(result.x * result.x + result.y * result.y + result.z * result.z);
				var vec2 = vec.next;
				var out1 = new Vector4(vec.x, vec.y, vec.z, vec.w);
				var s = 1 - ratio1;
				out1.x *= s;
				out1.y *= s;
				out1.z *= s;
				var out2 = new Vector4(vec2.x, vec2.y, vec2.z, vec2.w);
				out2.x *= ratio1;
				out2.y *= ratio1;
				out2.z *= ratio1;
				var result1 = new Vector4();
				result1.x = out1.x + out2.x;
				result1.y = out1.y + out2.y;
				result1.z = out1.z + out2.z;
				return new TimeVector(result1.x, result1.y, result1.z, result1.w);
			}
		}
		return _path.first();
	}

	// var strumTimeDiff = Conductor.songPosition - note.strumTime;     -- saw this in the Groovin.js
	public function executePath(currentBeat, strumTimeDiff:Float, column, player, pos):Vector4 {
		if (_path == null) {
			loadPath();
		}
		var path = getPointAlongPath(strumTimeDiff / -1500.0 * _pathDistance);
		var a = new Vector4(FlxG.width / 2, FlxG.height / 2 + 280, column % 4 * getOtherPercent("arrowshapeoffset", player) + pos.z);
		var result = new Vector4();
		result.x = path.x + a.x;
		result.y = path.y + a.y;
		result.z = path.z + a.z;
		var vec2 = result;
		var lerp = getPercent(player);
		var out1 = new Vector4(pos.x, pos.y, pos.z, pos.w);
		var s = 1 - lerp;
		out1.x *= s;
		out1.y *= s;
		out1.z *= s;
		var out2 = new Vector4(vec2.x, vec2.y, vec2.z, vec2.w);
		out2.x *= lerp;
		out2.y *= lerp;
		out2.z *= lerp;
		var result = new Vector4();
		result.x = out1.x + out2.x;
		result.y = out1.y + out2.y;
		result.z = out1.z + out2.z;
		return result;
	}

	public function getPercent(player:Int):Float {
		return 1;
	}

	public function getOtherPercent(modName:String, player:Int):Float {
		return 1;
	}
}

class ColorTransformRed extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.redOffset += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.redOffset += currentValue;
	}
}

class ColorTransformGreen extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.greenOffset += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.greenOffset += currentValue;
	}
}

class ColorTransformBlue extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.blueOffset += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.blueOffset += currentValue;
	}
}

class ColorTransformRainbowModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('spread', new ModifierSubValue(35.0));
	}

	function getRainbowColor(lane:Int, curPos:Float):FlxColor {
		var songMult = states.PlayState.songMultiplier;
		if (songMult == 0) songMult = 1.0;
		var spd = subValues.get('speed').value * songMult;
		var spread = subValues.get('spread').value;
		var hue = ((Conductor.songPosition * 0.001 * spd * 180.0) + (lane * spread)) % 360.0;
		if (hue < 0) hue += 360.0;
		return FlxColor.fromHSB(hue, 1.0, 1.0);
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (currentValue == 0) return;
		var mult = (currentValue > 1.0) ? (currentValue / 255.0) : currentValue;
		var col = getRainbowColor(lane, curPos);
		noteData.redOffset += col.red * mult;
		noteData.greenOffset += col.green * mult;
		noteData.blueOffset += col.blue * mult;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		if (currentValue == 0) return;
		var mult = (currentValue > 1.0) ? (currentValue / 255.0) : currentValue;
		var col = getRainbowColor(lane, 0);
		noteData.redOffset += col.red * mult;
		noteData.greenOffset += col.green * mult;
		noteData.blueOffset += col.blue * mult;
	}
}
class ColorTransformRainbow extends ColorTransformRainbowModifier {}

class ColorFillRed extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.hasColorFill = true;
		noteData.colorFillR += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.hasColorFill = true;
		noteData.colorFillR += currentValue;
	}
}

class ColorFillGreen extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.hasColorFill = true;
		noteData.colorFillG += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.hasColorFill = true;
		noteData.colorFillG += currentValue;
	}
}

class ColorFillBlue extends Modifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.hasColorFill = true;
		noteData.colorFillB += currentValue;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.hasColorFill = true;
		noteData.colorFillB += currentValue;
	}
}

class ColorFillAlpha extends Modifier {
	override public function getNotePath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteMath(noteData, lane, curPos, pf);
	}

	override public function getStrumPath(noteData:NotePositionData, lane:Int, pf:Int) {
		strumMath(noteData, lane, pf);
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.hasColorFill = true;
		noteData.colorFillAlpha = currentValue;
		noteData.colorFillAlphaExplicit = true;
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		noteData.hasColorFill = true;
		noteData.colorFillAlpha = currentValue;
		noteData.colorFillAlphaExplicit = true;
	}
}

class ColorFillModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('r', new ModifierSubValue(0.0));
		subValues.set('g', new ModifierSubValue(0.0));
		subValues.set('b', new ModifierSubValue(0.0));
		subValues.set('alpha', new ModifierSubValue(1.0));
	}

	override public function normalizeSubModName(subMod:String):String {
		switch (subMod.toLowerCase()) {
			case 'r' | 'red': return 'r';
			case 'g' | 'green': return 'g';
			case 'b' | 'blue': return 'b';
			case 'a' | 'alpha': return 'alpha';
		}
		return subMod;
	}

	override public function getNotePath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteMath(noteData, lane, curPos, pf);
	}

	override public function getStrumPath(noteData:NotePositionData, lane:Int, pf:Int) {
		strumMath(noteData, lane, pf);
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		applyColorFill(noteData);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		applyColorFill(noteData);
	}

	function applyColorFill(noteData:NotePositionData):Void {
		var a = getSub('alpha', 'a', 1.0);
		var r = getSub('r', 'red', 0.0);
		var g = getSub('g', 'green', 0.0);
		var b = getSub('b', 'blue', 0.0);

		if (currentValue == baseValue && r == 0 && g == 0 && b == 0) return;
		if (a <= 0) {
			noteData.colorFillAlpha = 0;
			noteData.colorFillAlphaExplicit = true;
			return;
		}

		var finalAlpha = (currentValue != baseValue) ? (currentValue * a) : a;
		if (finalAlpha <= 0) {
			noteData.colorFillAlpha = 0;
			noteData.colorFillAlphaExplicit = true;
			return;
		}

		noteData.hasColorFill = true;
		noteData.colorFillR += r;
		noteData.colorFillG += g;
		noteData.colorFillB += b;
		noteData.colorFillAlpha = finalAlpha;
		noteData.colorFillAlphaExplicit = true;
	}
}
class ColorFill extends ColorFillModifier {}

class ColorFillRainbowModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('spread', new ModifierSubValue(35.0));
		subValues.set('alpha', new ModifierSubValue(1.0));
	}

	function getRainbowColor(lane:Int, curPos:Float):FlxColor {
		var songMult = states.PlayState.songMultiplier;
		if (songMult == 0) songMult = 1.0;
		var spd = subValues.get('speed').value * songMult;
		var spread = subValues.get('spread').value;
		var hue = ((Conductor.songPosition * 0.001 * spd * 180.0) + (lane * spread)) % 360.0;
		if (hue < 0) hue += 360.0;
		return FlxColor.fromHSB(hue, 1.0, 1.0);
	}

	override public function getNotePath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		if (currentValue != baseValue) {
			noteMath(noteData, lane, curPos, pf);
		}
	}

	override public function getStrumPath(noteData:NotePositionData, lane:Int, pf:Int) {
		if (currentValue != baseValue) {
			strumMath(noteData, lane, pf);
		}
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		applyColorFillRainbow(noteData, lane, curPos);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		applyColorFillRainbow(noteData, lane, 0);
	}

	function applyColorFillRainbow(noteData:NotePositionData, lane:Int, curPos:Float):Void {
		var a = subValues.get('alpha').value;
		if (a <= 0 || currentValue <= 0) return;

		var fillAlpha:Float = currentValue * a;
		var col = getRainbowColor(lane, curPos);
		noteData.hasColorFill = true;
		noteData.colorFillR += col.red;
		noteData.colorFillG += col.green;
		noteData.colorFillB += col.blue;
		noteData.colorFillAlpha = fillAlpha;
		noteData.colorFillAlphaExplicit = true;
	}
}
class ColorFillRainbow extends ColorFillRainbowModifier {}

class SpiralXModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('spacing', new ModifierSubValue(0.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('offset', new ModifierSubValue(0.0));
	}

	function spiral(oteData:NotePositionData, lane:Int, curPos:Float, pf:Int, func:Float->Float):Float {
		var dist = subValues.get('spacing').value * 33.5;
		var beat = (((subValues.get('speed').value * states.PlayState.songMultiplier) * cast(FlxG.state, states.MusicBeatState).curDecBeat) + (subValues.get('offset').value)) * Math.PI / 4;
		var radiusOffset = -curPos / 4;
		var radius = radiusOffset + dist * lane % NoteMovement.keyCount;

		return func(-curPos / Conductor.crochet * Math.PI + beat) * radius * currentValue;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.x += spiral(noteData, lane, curPos, pf, Math.cos);
	}
}

class SpiralYModifier extends SpiralXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.y += spiral(noteData, lane, curPos, pf, Math.sin);
	}
}

class SpiralZModifier extends SpiralXModifier {
	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		noteData.z += spiral(noteData, lane, curPos, pf, Math.sin);
	}
}

class RingModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('amplitude', new ModifierSubValue(100.0));
	}

	function ringMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		var phase = (lane / NoteMovement.totalKeyCount) * Math.PI * 2;
		var angle = phase + (Conductor.songPosition * 0.001 * (subValues.get('speed').value * states.PlayState.songMultiplier));
		var amp = subValues.get('amplitude').value;

		noteData.x += Math.cos(angle) * amp * currentValue;
		noteData.z += Math.sin(angle) * amp * currentValue;
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		ringMath(noteData, lane, curPos, pf);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		ringMath(noteData, lane, 0, pf);
	}
}

class TrailModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('segments', new ModifierSubValue(4.0));
		subValues.set('spacing', new ModifierSubValue(15.0));
		subValues.set('speed', new ModifierSubValue(1.0));
		subValues.set('alpha', new ModifierSubValue(0.6));
	}

	override function gatherExtraNoteData(pf:Int):Array<NotePositionData> {
		if (currentValue == baseValue || renderer == null) return null;

		var extra:Array<NotePositionData> = [];
		var segCount = Std.int(Math.max(subValues.get('segments').value, 1));
		var spacing = subValues.get('spacing').value;
		var alphaStart = subValues.get('alpha').value;
		var maxDist = 2000.0;

		for (i in 0...renderer.notes.members.length) {
			var daNote = renderer.notes.members[i];
			if (daNote == null) continue;
			var lane = renderer.getLane(i);
			if (!checkLane(lane) || !checkPlayField(pf)) continue;

			var curPos = renderer.getNoteCurPos(i);
			curPos = renderer.modifierTable.applyCurPosMods(lane, curPos, pf);

			if ((daNote.wasGoodHit || (daNote.prevNote != null && daNote.prevNote.wasGoodHit)) && curPos >= 0 && daNote.isSustainNote)
				curPos = 0;

			if (Math.abs(curPos) > maxDist) continue;

			var noteDist = renderer.getNoteDist(i);
			noteDist = renderer.modifierTable.applyNoteDistMods(noteDist, lane, pf);

			var incomingAngle = renderer.modifierTable.applyIncomingAngleMods(lane, curPos, pf);
			if (noteDist < 0) incomingAngle[0] += 180;

			var origX = daNote.x;
			var origY = daNote.y;

			for (s in 0...segCount) {
				var trailCurPos = curPos - spacing * (s + 1) * currentValue;
				NoteMovement.setNotePath(daNote, lane, daNote.speed, trailCurPos, noteDist, incomingAngle[0], incomingAngle[1]);

				var trailData = renderer.createDataFromNote(i, pf, trailCurPos, noteDist, incomingAngle, daNote);
				renderer.modifierTable.applyNoteMods(trailData, lane, trailCurPos, pf);
				trailData.alpha *= alphaStart * (1 - (s / segCount));
				extra.push(trailData);
			}

			daNote.x = origX;
			daNote.y = origY;
		}
		return extra;
	}
}

class CopySpriteModifier extends SetTweenModifier {
	override function setupSubValues() {
		var subX = new ModifierSubValue(0.0);
		subValues.set('x', subX);
		subValues.set('offsetX', subX);
		var subY = new ModifierSubValue(-50.0);
		subValues.set('y', subY);
		subValues.set('offsetY', subY);
		var subZ = new ModifierSubValue(0.0);
		subValues.set('z', subZ);
		subValues.set('offsetZ', subZ);
		var subAmount = new ModifierSubValue(1.0);
		subValues.set('amount', subAmount);
		subValues.set('count', subAmount);
		subValues.set('alpha', new ModifierSubValue(1.0));
		subValues.set('scale', new ModifierSubValue(1.0));
		subValues.set('scaleX', new ModifierSubValue(1.0));
		subValues.set('scaleY', new ModifierSubValue(1.0));
		subValues.set('angle', new ModifierSubValue(0.0));
		subValues.set('angleX', new ModifierSubValue(0.0));
		subValues.set('angleY', new ModifierSubValue(0.0));
		subValues.set('angleZ', new ModifierSubValue(0.0));
		subValues.set('skewX', new ModifierSubValue(0.0));
		subValues.set('skewY', new ModifierSubValue(0.0));
		subValues.set('hitWindow', new ModifierSubValue(180.0));
	}

	override function gatherExtraNoteData(pf:Int):Array<NotePositionData> {
		if (currentValue <= 0.001 || renderer == null) return null;

		var count = Std.int(Math.max(getSub('amount', 'count', 1.0), 1));
		var offX = getSub('x', 'offsetX', 0.0);
		var rawY = getSub('y', 'offsetY', -50.0);
		var offY = isDownscroll() ? -rawY : rawY;
		var offZ = getSub('z', 'offsetZ', 0.0);
		var sc = getSub('scale', null, 1.0);
		var scX = getSub('scaleX', null, 1.0) * sc;
		var scY = getSub('scaleY', null, 1.0) * sc;
		var ang = getSub('angle', null, 0.0);
		var angX = getSub('angleX', null, 0.0);
		var angY = getSub('angleY', null, 0.0);
		var angZ = getSub('angleZ', null, 0.0) + ang;
		var skX = getSub('skewX', null, 0.0);
		var skY = getSub('skewY', null, 0.0);
		var alphaVal = getSub('alpha', null, 1.0) * currentValue;
		var hitWindow = getSub('hitWindow', null, 180.0);
		var songPos = Conductor.songPosition;

		if (alphaVal <= 0.001) return null;

		var extra:Array<NotePositionData> = [];
		var notesList = renderer.notes.members;
		var numNotes = notesList.length;

		for (i in 0...numNotes) {
			var daNote = notesList[i];
			if (daNote == null) continue;
			if (!daNote.alive || !daNote.visible) continue;
			if (daNote.isSustainNote) continue;

			var lane = renderer.getLane(i);
			if (!checkLane(lane) || !checkPlayField(pf)) continue;

			var timeDiff = daNote.strumTime - songPos;
			if (!daNote.wasGoodHit) {
				if (Math.abs(timeDiff) > 200) continue;
			} else {
				if (songPos - daNote.strumTime > 150) continue;
			}

			var curPos = renderer.getNoteCurPos(i);
			curPos = renderer.modifierTable.applyCurPosMods(lane, curPos, pf);

			var isAtStrum = daNote.wasGoodHit || (Math.abs(curPos) <= hitWindow) || (curPos <= 0 && curPos >= -hitWindow * 2.0);
			if (!isAtStrum) continue;

			var noteDist = renderer.getNoteDist(i);
			noteDist = renderer.modifierTable.applyNoteDistMods(noteDist, lane, pf);

			var incomingAngle = renderer.modifierTable.applyIncomingAngleMods(lane, curPos, pf);
			if (noteDist < 0) incomingAngle[0] += 180;

			var origX = daNote.x;
			var origY = daNote.y;

			NoteMovement.setNotePath(daNote, lane, daNote.speed, curPos, noteDist, incomingAngle[0], incomingAngle[1]);

			var baseCopy = renderer.createDataFromNote(i, pf, curPos, noteDist, incomingAngle, daNote);
			renderer.modifierTable.applyNoteMods(baseCopy, lane, curPos, pf);

			for (c in 0...count) {
				var step = c + 1;
				var copyData:NotePositionData = (c == 0) ? baseCopy : renderer.createDataFromNote(i, pf, curPos, noteDist, incomingAngle, daNote);
				if (c > 0) {
					copyData.x = baseCopy.x;
					copyData.y = baseCopy.y;
					copyData.z = baseCopy.z;
					copyData.scaleX = baseCopy.scaleX;
					copyData.scaleY = baseCopy.scaleY;
					copyData.angleX = baseCopy.angleX;
					copyData.angleY = baseCopy.angleY;
					copyData.angleZ = baseCopy.angleZ;
					copyData.skewX = baseCopy.skewX;
					copyData.skewY = baseCopy.skewY;
					copyData.alpha = baseCopy.alpha;
				}

				copyData.x += offX * step;
				copyData.y += offY * step;
				copyData.z += offZ * step;

				copyData.scaleX *= scX;
				copyData.scaleY *= scY;

				copyData.angleX += angX;
				copyData.angleY += angY;
				copyData.angleZ += angZ;

				copyData.skewX += skX;
				copyData.skewY += skY;

				var fade = (count > 1) ? (1.0 - (c / count) * 0.4) : 1.0;
				copyData.alpha = Math.max(0.0, Math.min(1.0, copyData.alpha * alphaVal * fade));

				copyData.finalizeColorFill();
				extra.push(copyData);
			}

			daNote.x = origX;
			daNote.y = origY;
		}

		return extra;
	}
}

class CopyNoteModifier extends CopySpriteModifier {}

class CopyStrumModifier extends SetTweenModifier {
	override function setupSubValues() {
		var subX = new ModifierSubValue(0.0);
		subValues.set('x', subX);
		subValues.set('offsetX', subX);
		var subY = new ModifierSubValue(0.0);
		subValues.set('y', subY);
		subValues.set('offsetY', subY);
		var subZ = new ModifierSubValue(0.0);
		subValues.set('z', subZ);
		subValues.set('offsetZ', subZ);
		var subAmount = new ModifierSubValue(1.0);
		subValues.set('amount', subAmount);
		subValues.set('count', subAmount);
		subValues.set('alpha', new ModifierSubValue(1.0));
		subValues.set('scale', new ModifierSubValue(1.0));
		subValues.set('scaleX', new ModifierSubValue(1.0));
		subValues.set('scaleY', new ModifierSubValue(1.0));
		subValues.set('angle', new ModifierSubValue(0.0));
		subValues.set('angleX', new ModifierSubValue(0.0));
		subValues.set('angleY', new ModifierSubValue(0.0));
		subValues.set('angleZ', new ModifierSubValue(0.0));
		subValues.set('skewX', new ModifierSubValue(0.0));
		subValues.set('skewY', new ModifierSubValue(0.0));
		subValues.set('forceStatic', new ModifierSubValue(1.0));
		subValues.set('applyMods', new ModifierSubValue(1.0));
	}

	override function gatherExtraStrumData(pf:Int):Array<NotePositionData> {
		if (currentValue <= 0.001 || renderer == null) return null;

		var count = Std.int(Math.max(getSub('amount', 'count', 1.0), 1));
		var offX = getSub('x', 'offsetX', 0.0);
		var rawY = getSub('y', 'offsetY', 0.0);
		var offY = isDownscroll() ? -rawY : rawY;
		var offZ = getSub('z', 'offsetZ', 0.0);
		var sc = getSub('scale', null, 1.0);
		var scX = getSub('scaleX', null, 1.0) * sc;
		var scY = getSub('scaleY', null, 1.0) * sc;
		var ang = getSub('angle', null, 0.0);
		var angX = getSub('angleX', null, 0.0);
		var angY = getSub('angleY', null, 0.0);
		var angZ = getSub('angleZ', null, 0.0) + ang;
		var skX = getSub('skewX', null, 0.0);
		var skY = getSub('skewY', null, 0.0);
		var baseAlpha = Math.max(0.0, Math.min(1.0, getSub('alpha', null, 1.0) * currentValue));
		var isStatic = getSub('forceStatic', null, 1.0) > 0.5;
		var applyMods = getSub('applyMods', null, 1.0) > 0.5;

		if (baseAlpha <= 0.001) return null;

		var extra:Array<NotePositionData> = [];
		var numStrums = renderer.strumGroup.members.length;

		for (lane in 0...numStrums) {
			if (!checkLane(lane) || !checkPlayField(pf)) continue;

			var defX = NoteMovement.defaultStrumX.length > lane ? NoteMovement.defaultStrumX[lane] : 0.0;
			var defY = NoteMovement.defaultStrumY.length > lane ? NoteMovement.defaultStrumY[lane] : 0.0;
			var defScale = NoteMovement.defaultScale.length > lane ? NoteMovement.defaultScale[lane] : 0.7;
			var defSkewX = NoteMovement.defaultSkewX.length > lane ? NoteMovement.defaultSkewX[lane] : 0.0;
			var defSkewY = NoteMovement.defaultSkewY.length > lane ? NoteMovement.defaultSkewY[lane] : 0.0;

			for (c in 0...count) {
				var step = c + 1;
				var copyData = NotePositionData.get();
				copyData.setupStrum(defX, defY, 0, lane, defScale, defScale, defSkewX, defSkewY, pf);

				if (pf < renderer.playfields.length)
					renderer.playfields[pf].applyOffsets(copyData);

				if (applyMods)
					renderer.modifierTable.applyStrumMods(copyData, lane, pf);

				copyData.x += offX * step;
				copyData.y += offY * step;
				copyData.z += offZ * step;

				copyData.scaleX = defScale * scX;
				copyData.scaleY = defScale * scY;

				copyData.angleX += angX;
				copyData.angleY += angY;
				copyData.angleZ += angZ;

				copyData.skewX += skX;
				copyData.skewY += skY;

				var fade = (count > 1) ? (1.0 - (c / count) * 0.4) : 1.0;
				copyData.alpha = Math.max(0.0, Math.min(1.0, baseAlpha * fade));
				copyData.forceStatic = isStatic;

				copyData.finalizeColorFill();
				extra.push(copyData);
			}
		}

		return extra;
	}
}
class WormModifier extends Modifier {
	override function setupSubValues() {
		subValues.set('spacing', new ModifierSubValue(230.0));
		subValues.set('count', new ModifierSubValue(20.0));
		subValues.set('speed', new ModifierSubValue(1.0));
	}

	function getRowLayout():{rowWidth:Float, fullRows:Int, remaining:Int, perRow:Int} {
		var ghostCount = Std.int(Math.max(subValues.get('count').value, 1));
		var spacing = subValues.get('spacing').value;
		var perRow = NoteMovement.totalKeyCount;
		var minX = NoteMovement.defaultStrumX[0];
		var maxX = NoteMovement.defaultStrumX[0];
		for (lane in 0...perRow) {
			var lx = NoteMovement.defaultStrumX[lane];
			if (lx < minX) minX = lx;
			if (lx > maxX) maxX = lx;
		}
		return {
			rowWidth: maxX + spacing - minX,
			fullRows: Std.int(ghostCount / perRow),
			remaining: ghostCount % perRow,
			perRow: perRow
		};
	}

	override function gatherExtraStrumData(pf:Int):Array<NotePositionData> {
		if (currentValue == baseValue || renderer == null) return null;

		var layout = getRowLayout();
		var scroll = Conductor.songPosition * 0.001 * (subValues.get('speed').value * states.PlayState.songMultiplier);
		var extra:Array<NotePositionData> = [];

		for (row in 0...layout.fullRows) {
			var rowOffset = layout.rowWidth * (row + 1) + scroll;
			for (lane in 0...layout.perRow) {
				if (!checkLane(lane) || !checkPlayField(pf)) continue;
				extra.push(makeRowStrum(lane, pf, rowOffset));
			}
		}
		if (layout.remaining > 0) {
			var rowOffset = layout.rowWidth * (layout.fullRows + 1) + scroll;
			for (lane in 0...layout.remaining) {
				if (!checkLane(lane) || !checkPlayField(pf)) continue;
				extra.push(makeRowStrum(lane, pf, rowOffset));
			}
		}
		return extra;
	}

	function makeRowStrum(lane:Int, pf:Int, offset:Float):NotePositionData {
		var scale = NoteMovement.defaultScale.length > lane ? NoteMovement.defaultScale[lane] : 0.7;
		var skewX = NoteMovement.defaultSkewX.length > lane ? NoteMovement.defaultSkewX[lane] : 0;
		var skewY = NoteMovement.defaultSkewY.length > lane ? NoteMovement.defaultSkewY[lane] : 0;
		var strumData = NotePositionData.get();
		strumData.setupStrum(NoteMovement.defaultStrumX[lane], NoteMovement.defaultStrumY[lane], 0, lane, scale, scale, skewX, skewY, pf);
		if (pf < renderer.playfields.length)
			renderer.playfields[pf].applyOffsets(strumData);
		renderer.modifierTable.applyStrumMods(strumData, lane, pf);
		strumData.x += offset;
		return strumData;
	}

	override function gatherExtraNoteData(pf:Int):Array<NotePositionData> {
		if (currentValue == baseValue || renderer == null) return null;

		var layout = getRowLayout();
		var scroll = Conductor.songPosition * 0.001 * (subValues.get('speed').value * states.PlayState.songMultiplier);

		var extra:Array<NotePositionData> = [];
		var maxDist = 2000.0;

		for (i in 0...renderer.notes.members.length) {
			var daNote = renderer.notes.members[i];
			if (daNote == null) continue;
			var lane = renderer.getLane(i);
			if (!checkLane(lane) || !checkPlayField(pf)) continue;

			var curPos = renderer.getNoteCurPos(i);
			curPos = renderer.modifierTable.applyCurPosMods(lane, curPos, pf);

			if ((daNote.wasGoodHit || (daNote.prevNote != null && daNote.prevNote.wasGoodHit)) && curPos >= 0 && daNote.isSustainNote)
				curPos = 0;

			if (Math.abs(curPos) > maxDist) continue;

			var noteDist = renderer.getNoteDist(i);
			noteDist = renderer.modifierTable.applyNoteDistMods(noteDist, lane, pf);

			var incomingAngle = renderer.modifierTable.applyIncomingAngleMods(lane, curPos, pf);
			if (noteDist < 0) incomingAngle[0] += 180;

			for (row in 0...layout.fullRows) {
				extra.push(makeRowNote(i, pf, curPos, noteDist, incomingAngle, layout.rowWidth * (row + 1) + scroll, daNote));
			}
			if (layout.remaining > 0 && lane < layout.remaining) {
				extra.push(makeRowNote(i, pf, curPos, noteDist, incomingAngle, layout.rowWidth * (layout.fullRows + 1) + scroll, daNote));
			}
		}
		return extra;
	}

	function makeRowNote(noteIndex:Int, pf:Int, curPos:Float, noteDist:Float, incomingAngle:Array<Float>, offset:Float, ?daNote:Note = null):NotePositionData {
		var noteData = renderer.createDataFromNote(noteIndex, pf, curPos, noteDist, incomingAngle, daNote);
		renderer.modifierTable.applyNoteMods(noteData, renderer.getLane(noteIndex), curPos, pf);
		noteData.x += offset;
		return noteData;
	}
}

class CameraModifier extends Modifier {
    override function setupSubValues() {
        subValues.set('camera', new ModifierSubValue(0.0));
        subValues.set('scrollX', new ModifierSubValue(0.0));
        subValues.set('scrollY', new ModifierSubValue(0.0));
        subValues.set('zoom', new ModifierSubValue(0.0));
        subValues.set('layer', new ModifierSubValue(0.0));
    }

    // If set to any non-empty id (name, .id or curCharacter), the renderer is
    // placed behind THAT object wherever it lives (stage bg, characters,
    // camGame or camHUD stuff, nested groups, lua sprites...). Wins over the
    // numeric `layer` subvalue below.
    public var layerId:String = null;

    var lastAppliedLayer:Int = 0;

    override public function getNotePath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
        var camVal = subValues.get('camera') != null ? subValues.get('camera').value : 0.0;
        var layVal = subValues.get('layer') != null ? subValues.get('layer').value : 0.0;
        var layName = subValues.get('layer') != null ? subValues.get('layer').name : '';
        var zVal = subValues.get('zoom') != null ? subValues.get('zoom').value : 0.0;
        var sxVal = subValues.get('scrollX') != null ? subValues.get('scrollX').value : 0.0;
        var syVal = subValues.get('scrollY') != null ? subValues.get('scrollY').value : 0.0;
        if (currentValue != baseValue || camVal != 0 || layVal != 0 || (layName != null && layName != '') || zVal != 0 || sxVal != 0 || syVal != 0) {
            noteMath(noteData, lane, curPos, pf);
        }
    }

    override public function getStrumPath(noteData:NotePositionData, lane:Int, pf:Int) {
        var camVal = subValues.get('camera') != null ? subValues.get('camera').value : 0.0;
        var layVal = subValues.get('layer') != null ? subValues.get('layer').value : 0.0;
        var layName = subValues.get('layer') != null ? subValues.get('layer').name : '';
        var zVal = subValues.get('zoom') != null ? subValues.get('zoom').value : 0.0;
        var sxVal = subValues.get('scrollX') != null ? subValues.get('scrollX').value : 0.0;
        var syVal = subValues.get('scrollY') != null ? subValues.get('scrollY').value : 0.0;
        if (currentValue != baseValue || camVal != 0 || layVal != 0 || (layName != null && layName != '') || zVal != 0 || sxVal != 0 || syVal != 0) {
            strumMath(noteData, lane, pf);
        }
    }

    override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
        var camValue = subValues.get('camera').value;
        var lay:Int = Std.int(subValues.get('layer').value);
        var layName:String = subValues.get('layer').name;
        var layWants:Bool = lay > 0 || (layName != null && layName != '');
        var zVal = subValues.get('zoom').value;
        var sxVal = subValues.get('scrollX').value;
        var syVal = subValues.get('scrollY').value;

        // forced-active: many charts only tween/set subvalues (e.g. camera:camera,
        // camera:layer) without ever turning the modifier itself on, so any active
        // subvalue enables it just the same as currentValue >= 0.5.
        var active:Bool = currentValue >= 0.5 || camValue != 0 || layWants || zVal != 0 || sxVal != 0 || syVal != 0;
        if (!active) {
            if (lastAppliedLayer != 0)
                restoreRenderer();
            return;
        }

        var useId:Bool = (layerId != null && layerId != '') || (layName != null && layName != '');
        var wantsLayer:Bool = layWants || useId;

        var targetCamName:String = "camGame";
        var roundedCam:Int = Math.round(camValue);
        if (roundedCam == 2) {
            targetCamName = "camOther";
        } else if (roundedCam == 0 && !wantsLayer && currentValue < 0.5) {
            targetCamName = "camHUD";
        } else {
            targetCamName = "camGame";
        }

        if (renderer != null && renderer.inEditor) {
            var editor:Dynamic = renderer.instance;
            if (targetCamName == "camHUD")
                noteData.camera = editor.camGame;
            else if (targetCamName == "camOther")
                noteData.camera = editor.camHUD;
            else
                noteData.camera = editor.camGamePreview;
        } else if (PlayState.instance != null) {
            if (targetCamName == "camGame") {
                noteData.camera = PlayState.instance.camGame;
            } else if (targetCamName == "camOther") {
                noteData.camera = PlayState.instance.camOther != null ? PlayState.instance.camOther : PlayState.instance.camHUD;
            } else {
                noteData.camera = PlayState.instance.camHUD;
            }

            if (wantsLayer) {
                var layoutKey = useId ? -1 : lay;
                if (lastAppliedLayer != layoutKey)
                    placeRendererBehind(lay, layoutKey);
            } else if (targetCamName == "camGame") {
                if (lastAppliedLayer != -999)
                    placeRendererBehind(4, -999);
            } else if (lastAppliedLayer != 0) {
                restoreRenderer();
            }
        }
        noteData.cameraScrollX = sxVal;
        noteData.cameraScrollY = syVal;
        noteData.cameraZoom = zVal;
    }

    override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
        noteMath(noteData, lane, 0, pf);
    }

    // Puts the renderer just before an arbitrary object, wherever it lives
    // (a nested group, the stage, characters, camHUD stuff, etc).
    // Resolution order: layerId field -> "layer" subvalue name -> numeric quick-layers:
    // 1=gf, 2=boyfriend, 3=dad, 4=stage (behind every background),
    // 5=foreground sprites, 6=infrontOfGF sprites.
    function placeRendererBehind(layer:Int, layoutKey:Int) {
        if (renderer == null || renderer.inEditor) return;
        var state = PlayState.instance;
        if (state == null) return;

        var target:Dynamic = null;
        #if LEATHER
        var layName:String = subValues.get('layer').name;
        if (layerId != null && layerId != '') {
            target = findById(state, layerId);
            if (target == null)
                target = resolveLeatherId(state, layerId);
        } else if (layName != null && layName != '') {
            target = findById(state, layName);
            if (target == null)
                target = resolveLeatherId(state, layName);
        } else switch (layer) {
            case 1:
                target = PlayState.gf;
            case 2:
                target = PlayState.boyfriend;
            case 3:
                target = PlayState.dad;
            case 4:
                target = state.stage;
            case 5:
                target = state.stage.foregroundSprites;
            case 6:
                target = state.stage.infrontOfGFSprites;
            default:
                target = state.stage;
        }
        #end
        if (target == null) {
            var r:FlxObject = renderer;
            var parent = findParent(state, r);
            if (parent != null)
                parent.remove(r);
            state.insert(0, r);
            lastAppliedLayer = layoutKey;
            return;
        }

        var actualTarget:Dynamic = target;
        #if LEATHER
        if (Std.isOfType(target, game.Character)) {
            var c:game.Character = cast target;
            if (c.otherCharacters != null && c.otherCharacters.length > 0)
                actualTarget = c.otherCharacters[0];
        }
        #end

        var parent = findParent(state, actualTarget);
        if (parent == null)
            return;
        var targetIndex:Int = (cast parent.members:Array<Dynamic>).indexOf(actualTarget);
        if (targetIndex < 0)
            return;

        var r:FlxObject = renderer;
        var rendererParent = findParent(state, r);
        if (rendererParent == parent && (cast parent.members:Array<Dynamic>).indexOf(r) == targetIndex) {
            lastAppliedLayer = layoutKey;
            return;
        }
        if (rendererParent != null)
            rendererParent.remove(r);
        parent.insert(targetIndex, r);
        lastAppliedLayer = layoutKey;
    }

    function restoreRenderer() {
        if (renderer == null || renderer.inEditor) return;
        var state = PlayState.instance;
        if (state == null) return;

        var r:FlxObject = renderer;
        var parent = findParent(state, r);
        if (parent != null)
            parent.remove(r);
        state.add(r);
        lastAppliedLayer = 0;
    }

    // Deep search: returns the group that DIRECTLY contains target.
    function findParent(group:Dynamic, target:Dynamic):Dynamic {
        if (group == null) return null;
        var members:Array<Dynamic> = cast group.members;
        if (members == null) return null;
        if (members.indexOf(target) >= 0) return group;
        for (m in members) {
            if (m == null) continue;
            if (isGroup(m)) {
                var p = findParent(m, target);
                if (p != null) return p;
            }
        }
        return null;
    }

    // Deep search by name/id/curCharacter; returns the object itself.
    function findById(group:Dynamic, id:String):Dynamic {
        if (group == null) return null;
        var members:Array<Dynamic> = cast group.members;
        if (members == null) return null;
        for (m in members) {
            if (m == null) continue;
            if (Reflect.field(m, "name") == id) return m;
            if (Reflect.hasField(m, "curCharacter") && Std.string(Reflect.field(m, "curCharacter")) == id) return m;
            if (Reflect.hasField(m, "id") && Std.string(Reflect.field(m, "id")) == id) return m;
            if (isGroup(m)) {
                var r = findById(m, id);
                if (r != null) return r;
            }
        }
        return null;
    }

    // Duck-type check: anything exposing a members Array acts as a group.
    function isGroup(o:Dynamic):Bool {
        return o != null && Reflect.hasField(o, "members") && Std.isOfType(Reflect.field(o, "members"), Array);
    }

    #if LEATHER
    // Extra id lookup for things that don't carry a matching .name in the
    // members tree: lua sprites (makeStageSprite/makeLuaSprite), PlayState
    // instance/static fields (gf, boyfriend, dad, stage, healthBar...), and
    // stage props. Mirrors the engine's own getActorByName().
    function resolveLeatherId(state:PlayState, id:String):Dynamic {
        var spr:Dynamic = LuaScript.lua_Sprites.get(id);
        if (spr != null && (Std.isOfType(spr, FlxObject) || isGroup(spr))) return spr;

        var prop:Dynamic = Reflect.getProperty(state, id);
        if (prop == null) prop = Reflect.getProperty(PlayState, id);
        if (prop != null && (Std.isOfType(prop, FlxObject) || isGroup(prop))) return prop;

        if (state.stage != null) {
            var stageProp:Dynamic = Reflect.getProperty(state.stage, id);
            if (stageProp != null && (Std.isOfType(stageProp, FlxObject) || isGroup(stageProp))) return stageProp;
        }
        return null;
    }
    #end
}


class InfiniteFormModifier extends Modifier {
	override function setupSubValues() {
		subValues.set("speed", new ModifierSubValue(1.0));
		subValues.set("amplitude", new ModifierSubValue(600.0));
		subValues.set("phase", new ModifierSubValue(0.0));
	}

	function getCenterX():Float {
		var totalX:Float = 0;
		for (x in NoteMovement.defaultStrumX)
			totalX += x;
		return totalX / NoteMovement.defaultStrumX.length;
	}

	function getCenterY():Float {
		return flixel.FlxG.height / 2 - 56;
	}

	function infinityMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int, isStrum:Bool = false) {
		var mult = states.PlayState.songMultiplier;
		if (mult == 0) mult = 1.0;
		var speed = subValues.get("speed").value * mult;
		var amp = subValues.get("amplitude").value;
		var phase = subValues.get("phase").value * Math.PI / 4;

		var safeAmp = amp;
		if (safeAmp == 0) safeAmp = 1.0;
		
		// To prevent desync/visual acceleration at massive amplitudes, we MUST decouple physical speed from amplitude.
		// A constant of 0.75 is a good middle ground: it's playable, doesn't cause desync, and traces a good amount of the curve.
		var dynamicMult = 0.75 / Math.abs(safeAmp);

		var centerX = getCenterX();
		var centerY = getCenterY();

		if (isStrum) {
			noteData.x += (centerX - noteData.x) * currentValue;
			noteData.y += (centerY - noteData.y) * currentValue;
		}

		if (!isStrum) {
			var t = (curPos * dynamicMult * speed) + phase + (Math.PI / 2);
			var infX = amp * Math.cos(t);
			var infY = (amp * Math.sin(2.0 * t)) / 2.0;

			var targetX = centerX + infX;
			var targetY = centerY + infY;

			noteData.x += (targetX - noteData.x) * currentValue;
			noteData.y += (targetY - noteData.y) * currentValue;
		}
	}

	override function noteMath(noteData:NotePositionData, lane:Int, curPos:Float, pf:Int) {
		infinityMath(noteData, lane, curPos, pf, false);
	}

	override function strumMath(noteData:NotePositionData, lane:Int, pf:Int) {
		infinityMath(noteData, lane, 0, pf, true);
	}
}
