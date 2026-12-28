package math;

import flixel.math.FlxPoint;
import flixel.math.FlxAngle;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.util.FlxColor;
import flixel.tweens.FlxEase;
import flixel.FlxSprite;

class TweenGraph extends FlxSpriteGroup {
    public var ease(default, set):EaseFunction = FlxEase.linear;
    private var lerp:Float = 1.0;

    override public function new() {
        super();
        var size = 32;
        for(i in 0...size){
            var sprite:FlxSprite = new FlxSprite();
            sprite.makeSolid(4, 4, FlxColor.interpolate(FlxColor.BLUE, FlxColor.GREEN, i / (size - 1)));
            sprite.ID = i;
            sprite.x = (i / (size - 1)) * 100;
            sprite.origin.set(0, 0);
            add(sprite);
        }
        set_ease(FlxEase.linear);
    }

    override function update(elapsed:Float) {
        super.update(elapsed);
        try {
            if(lerp < 1.0){
                lerp += elapsed;
            }
            if(lerp > 1.0){
                lerp = 1.0;
            }
            var len = members.length;
            if (len <= 1) return;
            for(i in 0...len){
                var member = members[i];
                if (member == null) continue;
                var t = (len > 1) ? (member.ID / (len - 1)) : 0;
                var eased = (ease != null ? ease(t) : t);
                member.y = FlxMath.lerp(member.y, (-eased * 100) + 100 + y, lerp);
                if (i < len - 1) {
                    var nextMember = members[i + 1];
                    if (nextMember == null) continue;
                    var next:FlxPoint = nextMember.getPosition();
                    if (next != null) {
                        member.angle = FlxAngle.angleBetweenPoint(member, next, true);
                        var dx = next.x - member.x;
                        var dy = next.y - member.y;
                        var dist = Math.sqrt(dx * dx + dy * dy);
                        if (dist > 0)
                            member.setGraphicSize(dist, member.height);
                        next.put();
                    }
                }
            }
        } catch (e:Dynamic) {
            // Prevent preview graph from crashing the whole editor.
            // trace('[TweenGraph] update error: ' + e);
        }
    }

    @:noCompletion
    private function set_ease(ease:EaseFunction) {
        lerp = 0;
        if (ease == null)
            ease = FlxEase.linear;
        return this.ease = ease;
    }
}