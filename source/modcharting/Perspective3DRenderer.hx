package modcharting;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.graphics.tile.FlxDrawTrianglesItem.DrawData;
import flixel.math.FlxMatrix;
import openfl.geom.Matrix3D;
import openfl.geom.Vector3D;

/**
 * Renders a FlxSprite with real 3D perspective (4-corner UVT projection)
 * for angleX / angleY rotations without altering FlxSprite3D.
 */
class Perspective3DRenderer {
	static inline final DEG_TO_RAD:Float = 0.017453292519943295;

	static var _rotMat:Matrix3D = new Matrix3D();
	static var _frameMat:FlxMatrix = new FlxMatrix();
	static var _cornerVec:Vector3D = new Vector3D();
	static var _triIndices:DrawData<Int> = DrawData.ofArray([0, 1, 2, 0, 2, 3]);
	static var _colors:DrawData<Int> = DrawData.ofArray([0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF]);
	static var _rotX:Array<Float> = [0, 0, 0, 0];
	static var _rotY:Array<Float> = [0, 0, 0, 0];
	static var _verts:DrawData<Float> = new DrawData<Float>(8, true);
	static var _uvt:DrawData<Float> = new DrawData<Float>(12, true);

	public static function draw(sprite:FlxSprite, noteData:NotePositionData):Void {
		if (noteData.alpha <= 0 || sprite.alpha <= 0)
			return;

		var fr = sprite.frame.frame;
		if (fr.width <= 0 || fr.height <= 0)
			return;

		sprite.frame.prepareMatrix(_frameMat, FlxFrameAngle.ANGLE_0, sprite.flipX, sprite.flipY);

		var skX:Float = Math.tan(noteData.skewX * DEG_TO_RAD);
		var skY:Float = Math.tan(noteData.skewY * DEG_TO_RAD);
		_rotMat.identity();
		_rotMat.appendRotation(noteData.angleZ + sprite.angle, Vector3D.Z_AXIS);
		_rotMat.appendRotation(noteData.angleY, Vector3D.Y_AXIS);
		_rotMat.appendRotation(noteData.angleX, Vector3D.X_AXIS);

		var focalPx:Float = 320.0 / Math.max(0.05, Math.tan(ModchartUtil.defaultFOV * 0.5 * DEG_TO_RAD));
		var gw:Float = sprite.graphic.width, gh:Float = sprite.graphic.height;
		var u0:Float = fr.x / gw, v0:Float = fr.y / gh;
		var u1:Float = (fr.x + fr.width) / gw, v1:Float = (fr.y + fr.height) / gh;
		_uvt[0] = u0; _uvt[1] = v0;
		_uvt[3] = u1; _uvt[4] = v0;
		_uvt[6] = u1; _uvt[7] = v1;
		_uvt[9] = u0; _uvt[10] = v1;

		var halfFW:Float = sprite.frameWidth * 0.5;
		var halfFH:Float = sprite.frameHeight * 0.5;
		for (i in 0...4) {
			var rx:Float = (i == 1 || i == 2) ? fr.width : 0;
			var ry:Float = (i >= 2) ? fr.height : 0;
			var fx:Float = (rx * _frameMat.a + ry * _frameMat.c + _frameMat.tx - halfFW) * sprite.scale.x;
			var fy:Float = (rx * _frameMat.b + ry * _frameMat.d + _frameMat.ty - halfFH) * sprite.scale.y;

			_cornerVec.setTo(fx + fy * skX, fy + fx * skY, 0);
			var p = _rotMat.transformVector(_cornerVec);
			var ps:Float = focalPx / Math.max(40.0, focalPx - p.z);
			_rotX[i] = p.x * ps;
			_rotY[i] = p.y * ps;
			_uvt[i * 3 + 2] = ps;
		}

		var worldCX:Float = sprite.x - sprite.offset.x + halfFW;
		var worldCY:Float = sprite.y - sprite.offset.y + halfFH;
		for (cam in sprite.cameras) {
			if (!cam.visible || !cam.exists)
				continue;
			var cx:Float = worldCX - cam.scroll.x * sprite.scrollFactor.x;
			var cy:Float = worldCY - cam.scroll.y * sprite.scrollFactor.y;
			var minX = Math.POSITIVE_INFINITY, minY = minX, maxX = Math.NEGATIVE_INFINITY, maxY = maxX;
			for (i in 0...4) {
				var vx = cx + _rotX[i], vy = cy + _rotY[i];
				_verts[i * 2] = vx;
				_verts[i * 2 + 1] = vy;
				if (vx < minX) minX = vx;
				if (vx > maxX) maxX = vx;
				if (vy < minY) minY = vy;
				if (vy > maxY) maxY = vy;
			}
			if (maxX <= 0 || minX >= cam.width || maxY <= 0 || minY >= cam.height)
				continue;
			cam.drawTriangles(sprite.graphic, _verts, _triIndices, _uvt, _colors, null, sprite.blend, false, sprite.antialiasing, sprite.colorTransform, sprite.shader);
		}
	}
}
