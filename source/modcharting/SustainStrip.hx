package modcharting;

import flixel.graphics.tile.FlxDrawTrianglesItem.DrawData;
import openfl.geom.Vector3D;
#if LEATHER
import game.Note;
#elseif (PSYCH && PSYCHVERSION >= "0.7")
import objects.Note;
#else
import Note;
#end
import flixel.FlxStrip;
using StringTools;

class SustainStrip extends FlxStrip
{
    public static final noteUV:Array<Float> = [
        0,0,1, //top left
        1,0,1, //top right
        0,0.5,1, //half left
        1,0.5,1, //half right    
        0,1,1, //bottom left
        1,1,1, //bottom right 
    ];
    static final DEG_TO_RAD:Float = 0.017453292519943295;
    public static final noteIndices:Array<Int> = [
        0,1,2,1,3,2, 2,3,4,3,4,5
        //makes 4 triangles
    ];

    public static var frameCache:Map<String, flixel.graphics.FlxGraphic> = new Map();

    public static function clearCache():Void {
        for (key in frameCache.keys()) {
            var grp = frameCache.get(key);
            if (grp != null) {
                try {
                    flixel.FlxG.bitmap.remove(grp);
                    grp.destroy();
                } catch (e:Dynamic) {}
            }
        }
        frameCache.clear();
    }

    public var daNote:Note;
    var cachedVerts:Array<Float> = [];
    public var loadedValidGraphic:Bool = false;
    public var loadedFrame:Dynamic = null;

    public function updateGraphic(?force:Bool = false):Void {
        if (daNote == null) return;

        var isConnected:Bool = Modifier.SustainConnectModifier.isOutgoingConnected(daNote) || Modifier.SustainConnectModifier.isIncomingConnected(daNote);
        var targetFrame = daNote.frame;

        if (isConnected && daNote.animation != null && daNote.animation.getByName("hold") != null) {
            var hAnim = daNote.animation.getByName("hold");
            if (hAnim != null && hAnim.frames != null && hAnim.frames.length > 0 && daNote.frames != null) {
                var fIdx = (hAnim.frames.length > 1) ? hAnim.frames[1] : hAnim.frames[0];
                if (fIdx >= 0 && fIdx < daNote.frames.frames.length)
                    targetFrame = daNote.frames.frames[fIdx];
            }
        }

        var frameChanged:Bool = (targetFrame != loadedFrame);
        if (!force && !frameChanged && loadedValidGraphic && graphic != null && graphic.bitmap != null && graphic.bitmap.width > 1 && graphic.bitmap.height > 1)
            return;

        var frameKey:String = "";
        if (targetFrame != null) {
            var parentKey:String = (targetFrame.parent != null && targetFrame.parent.key != null) ? targetFrame.parent.key : "unk";
            var fName:String = (targetFrame.name != null) ? targetFrame.name : Std.string(targetFrame.frame);
            frameKey = parentKey + "::" + fName;
        }

        if (frameKey != "" && frameCache.exists(frameKey)) {
            var cached = frameCache.get(frameKey);
            if (cached != null && cached.bitmap != null && cached.bitmap.width > 1 && cached.bitmap.height > 1) {
                loadGraphic(cached);
                shader = daNote.shader;
                antialiasing = daNote.antialiasing;
                loadedValidGraphic = true;
                loadedFrame = targetFrame;
                return;
            }
        }

        try {
            // Keep source frame clean and upright (unflipped) so the GPU mesh handles
            // vertical reflection (reflected sprite) deterministically in both PlayState and Editor.
            var wasFlipped = daNote.flipY;
            daNote.flipY = false;
            var pixels:openfl.display.BitmapData = null;
            if (targetFrame != null && targetFrame.parent != null && targetFrame.parent.bitmap != null) {
                pixels = targetFrame.paint(null, null, false, false);
            }
            if (pixels == null) {
                pixels = daNote.updateFramePixels();
            }
            daNote.flipY = wasFlipped;

            if (pixels != null && pixels.width > 1 && pixels.height > 1) {
                var uniqueKey:String = (frameKey != "") ? ("sustain_strip::" + frameKey) : null;
                var grp:flixel.graphics.FlxGraphic = flixel.FlxG.bitmap.add(pixels, false, uniqueKey);
                grp.persist = true;
                grp.destroyOnNoUse = false;
                if (frameKey != "")
                    frameCache.set(frameKey, grp);
                loadGraphic(grp);
                shader = daNote.shader;
                antialiasing = daNote.antialiasing;
                loadedValidGraphic = true;
                loadedFrame = targetFrame;
            }
        } catch (e:Dynamic) {}
    }

    override public function new(daNote:Note)
    {
        this.daNote = daNote;
        daNote.alpha = 1;
        super(0,0);
        updateGraphic(true);
        for (uv in noteUV)
            uvtData.push(uv);
        for (i in 0...6) {
            vertices.push(0);
            vertices.push(0);
            colors.push(0xFFFFFFFF);
        }
        for (ind in noteIndices)
            indices.push(ind);
    }

    static inline function safeScale(z:Float):Float {
        return (z > -0.001 && z < 0.001) ? 1.0 : (1.0 / -z);
    }

    override public function draw():Void {
        super.draw();
    }

    override public function destroy():Void {
        super.destroy();
    }

    public function constructVertices(noteData:NotePositionData, thisNotePos:Vector3D, nextHalfNotePos:NotePositionData, nextNotePos:NotePositionData, flipGraphic:Bool, reverseClip:Bool)
    {
        var isConnected:Bool = Modifier.SustainConnectModifier.isOutgoingConnected(daNote) || Modifier.SustainConnectModifier.isIncomingConnected(daNote);
        if (!loadedValidGraphic || daNote.frame != loadedFrame || isConnected)
            updateGraphic();

        var yOffset:Float = flipGraphic ? 1 : -1; // fix small rasterizer gaps along scroll direction
        if (reverseClip)
            yOffset *= -1;

        if (cachedVerts.length != 12)
            cachedVerts = [for (i in 0...12) 0.0];

        var frameW:Float = (daNote.frameWidth > 0) ? daNote.frameWidth : 50.0;
        var focalPx:Float = 320.0 / Math.max(0.05, Math.tan(ModchartUtil.defaultFOV * 0.5 * DEG_TO_RAD));
        var pivotY:Float = thisNotePos.y;

        inline function setRow(row:Int, rx:Float, ry:Float, rz:Float, scX:Float, ay:Float):Void {
            var halfW:Float = (frameW * safeScale(rz) * scX) * 0.5;
            var vi:Int = row * 4, ti:Int = row * 6;
            if (ay != 0) {
                var px:Float = halfW * Math.cos(ay * DEG_TO_RAD);
                var pz:Float = -halfW * Math.sin(ay * DEG_TO_RAD);
                var psL:Float = focalPx / Math.max(40.0, focalPx + pz);
                var psR:Float = focalPx / Math.max(40.0, focalPx - pz);
                var dyRel:Float = ry - pivotY;
                cachedVerts[vi]     = rx - px * psL;
                cachedVerts[vi + 1] = pivotY + dyRel * psL + yOffset;
                cachedVerts[vi + 2] = rx + px * psR;
                cachedVerts[vi + 3] = pivotY + dyRel * psR + yOffset;
                uvtData[ti + 2] = psL;
                uvtData[ti + 5] = psR;
            } else {
                cachedVerts[vi] = rx - halfW; cachedVerts[vi + 2] = rx + halfW;
                cachedVerts[vi + 1] = cachedVerts[vi + 3] = ry + yOffset;
                uvtData[ti + 2] = uvtData[ti + 5] = 1.0;
            }
        }

        var ay0 = noteData.usePersp3D ? noteData.angleY : 0.0;
        var ay1 = nextHalfNotePos.usePersp3D ? nextHalfNotePos.angleY : 0.0;
        var ay2 = nextNotePos.usePersp3D ? nextNotePos.angleY : 0.0;
        setRow(0, thisNotePos.x, thisNotePos.y, thisNotePos.z, noteData.scaleX, ay0);
        setRow(1, nextHalfNotePos.x, nextHalfNotePos.y, nextHalfNotePos.z, nextHalfNotePos.scaleX, ay1);
        setRow(2, nextNotePos.x, nextNotePos.y, nextNotePos.z, nextNotePos.scaleX, ay2);

        // Optimized zero-allocation vertex update (no cachedVerts.copy() per frame)
        if (vertices == null || vertices.length != 12)
        {
            vertices = new DrawData(12, true, cachedVerts);
        }
        else
        {
            for (i in 0...12)
                vertices[i] = cachedVerts[i];
        }
    }
}