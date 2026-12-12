package modcharting;

import openfl.geom.Vector3D;
import flixel.FlxSprite;
import modcharting.PlayfieldRenderer.StrumNoteType;
#if LEATHER
import game.Note;
#elseif (PSYCH && PSYCHVERSION >= "0.7")
import objects.Note;
#else
import Note;
#end

using StringTools;

class NoteRenderer {
	static var _vec3:Vector3D = new Vector3D();
	static var _vec3b:Vector3D = new Vector3D();

	public static function addDataToStrum(strumData:NotePositionData, strum:StrumNoteType):Void {
		strum.x = strumData.x;
		strum.y = strumData.y;
		strum.angle3D.x = strumData.angleX;
		strum.angle3D.y = strumData.angleY;
		strum.angle3D.z = strumData.angleZ;
		strum.scale.x = strumData.scaleX;
		strum.scale.y = strumData.scaleY;
		strum.skew.x = strumData.skewX;
		strum.skew.y = strumData.skewY;
		strum.setColorTransform(
			strumData.redMultiplier,
			strumData.greenMultiplier,
			strumData.blueMultiplier,
			strumData.alpha,
			strumData.redOffset,
			strumData.greenOffset,
			strumData.blueOffset
		);
	}

	public static function addDataToNote(noteData:NotePositionData, daNote:Dynamic):Void {
		daNote.x = noteData.x;
		daNote.y = noteData.y;
		daNote.z = noteData.z;
		if (daNote.angle3D != null) {
			daNote.angle3D.x = noteData.angleX;
		daNote.angle3D.y = noteData.angleY;
		daNote.angle3D.z = noteData.angleZ;
		} else {
			daNote.angle = noteData.angleZ;
		}
		daNote.scale.x = noteData.scaleX;
		daNote.scale.y = noteData.scaleY;
		if (daNote.skew != null) {
			daNote.skew.x = noteData.skewX;
		daNote.skew.y = noteData.skewY;
		}
		daNote.setColorTransform(
			noteData.redMultiplier,
			noteData.greenMultiplier,
			noteData.blueMultiplier,
			noteData.alpha,
			noteData.redOffset,
			noteData.greenOffset,
			noteData.blueOffset
		);
	}

	public static function drawStrum(renderer:PlayfieldRenderer, noteData:NotePositionData):Void {
		if (noteData.alpha <= 0)
			return;

		var strumNote = renderer.strumGroup.members[noteData.index];
		var usePersp3D:Bool = (noteData.angleX != 0 || noteData.angleY != 0);
		var changeX:Bool = noteData.z != 0;
		var thisNotePos:Vector3D;

		if (changeX) {
			_vec3b.setTo(noteData.x + (strumNote.width / 2), noteData.y + (strumNote.height / 2), noteData.z * 0.001);
			thisNotePos = ModchartUtil.calculatePerspective(
				_vec3b,
				ModchartUtil.defaultFOV * (Math.PI / 180),
				-(strumNote.width / 2),
				-(strumNote.height / 2)
			);
		} else {
			_vec3.setTo(noteData.x, noteData.y, 0);
			thisNotePos = _vec3;
		}

		noteData.x = thisNotePos.x;
		noteData.y = thisNotePos.y;
		if (changeX) {
			noteData.scaleX *= (1 / -thisNotePos.z);
			noteData.scaleY *= (1 / -thisNotePos.z);
		}

		addDataToStrum(noteData, strumNote);
		strumNote.scrollFactor.set(noteData.cameraScrollX, noteData.cameraScrollY);
		strumNote.cameras = (noteData.camera != null) ? [noteData.camera] : renderer.cameras;

		var oldX = strumNote.x;
		var oldY = strumNote.y;
		var oldScaleX = strumNote.scale.x;
		var oldScaleY = strumNote.scale.y;
		var oldOffsetX = strumNote.offset.x;
		var oldOffsetY = strumNote.offset.y;
		var oldOriginX = strumNote.origin.x;
		var oldOriginY = strumNote.origin.y;
		var oldFrame = strumNote.frame;

		if (noteData.forceStatic && strumNote.animation != null) {
			var staticAnim = strumNote.animation.getByName('static');
			if (staticAnim != null && staticAnim.frames != null && staticAnim.frames.length > 0 && strumNote.frames != null) {
				var frameIdx = staticAnim.frames[0];
				if (frameIdx >= 0 && frameIdx < strumNote.frames.frames.length) {
					strumNote.frame = strumNote.frames.frames[frameIdx];
					strumNote.centerOffsets();
					strumNote.centerOrigin();
				}
			}
		}

		ModchartUtil.applyCameraZoomToSprite(strumNote, noteData.camera, noteData.cameraZoom);

		var savedShader = strumNote.shader;
		if (noteData.hasColorFill) strumNote.shader = null;
		if (usePersp3D) {
			Perspective3DRenderer.draw(strumNote, noteData);
		} else {
			strumNote.draw();
		}
		strumNote.shader = savedShader;

		strumNote.frame = oldFrame;
		strumNote.x = oldX;
		strumNote.y = oldY;
		strumNote.scale.x = oldScaleX;
		strumNote.scale.y = oldScaleY;
		strumNote.offset.set(oldOffsetX, oldOffsetY);
		strumNote.origin.set(oldOriginX, oldOriginY);
	}

	public static function drawNote(renderer:PlayfieldRenderer, noteData:NotePositionData):Void {
		if (noteData.alpha <= 0.001 || !renderer.visible || renderer.alpha <= 0.001)
			return;

		var changeX:Bool = noteData.z != 0;
		var daNote:flixel.FlxSprite = (noteData.customSprite != null) ? noteData.customSprite : (noteData.index >= 0 && noteData.index < renderer.notes.members.length ? renderer.notes.members[noteData.index] : null);
		if (daNote == null)
			return;
		var thisNotePos:Vector3D;

		var baseScaleX:Float = (NoteMovement.defaultScale != null && noteData.lane >= 0 && noteData.lane < NoteMovement.defaultScale.length)
			? NoteMovement.defaultScale[noteData.lane]
			: noteData.scaleX;
		var noteW:Float = (daNote.frameWidth > 0 ? daNote.frameWidth : 160) * baseScaleX;
		var noteOffsetX:Float = (Std.isOfType(daNote, Note)) ? ModchartUtil.getNoteOffsetX(cast daNote, renderer.instance) : 0;

		var usePersp3D:Bool = (noteData.angleX != 0 || noteData.angleY != 0);

		if (changeX) {
			_vec3b.setTo(
				noteData.x + (noteW / 2) + noteOffsetX,
				noteData.y + (daNote.height / 2),
				noteData.z * 0.001
			);
			thisNotePos = ModchartUtil.calculatePerspective(
				_vec3b,
				ModchartUtil.defaultFOV * (Math.PI / 180),
				-(noteW / 2),
				-(daNote.height / 2)
			);
		} else {
			_vec3.setTo(noteData.x + noteOffsetX, noteData.y, 0);
			thisNotePos = _vec3;
		}

		if (Std.isOfType(daNote, FlxSprite3D) && cast(daNote, FlxSprite3D).isSustainNote) {
			if (daNote.animation != null && daNote.animation.curAnim != null && !daNote.animation.curAnim.name.endsWith("end")) {
				if (Std.isOfType(daNote, Note))
					noteData.scaleY *= SustainRenderer.sustainScaleMultiplier(cast daNote, noteData.lane);
			}
		}

		noteData.x = thisNotePos.x;
		noteData.y = thisNotePos.y;
		if (changeX) {
			noteData.scaleX *= (1 / -thisNotePos.z);
			noteData.scaleY *= (1 / -thisNotePos.z);
		}

		addDataToNote(noteData, daNote);
		daNote.scrollFactor.set(noteData.cameraScrollX, noteData.cameraScrollY);
		daNote.cameras = (noteData.camera != null) ? [noteData.camera] : renderer.cameras;

		var oldX = daNote.x;
		var oldY = daNote.y;
		var oldScaleX = daNote.scale.x;
		var oldScaleY = daNote.scale.y;

		ModchartUtil.applyCameraZoomToSprite(daNote, noteData.camera, noteData.cameraZoom);

		var savedNoteShader = daNote.shader;
		if (noteData.hasColorFill) daNote.shader = null;
		if (usePersp3D) {
			Perspective3DRenderer.draw(daNote, noteData);
		} else {
			daNote.draw();
		}
		daNote.shader = savedNoteShader;

		daNote.x = oldX;
		daNote.y = oldY;
		daNote.scale.x = oldScaleX;
		daNote.scale.y = oldScaleY;
	}
}
