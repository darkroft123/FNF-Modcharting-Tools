package modcharting;

import haxe.Json;
import openfl.net.FileReference;
import flixel.FlxG;
#if LUA_ALLOWED
import llua.Lua;
import llua.LuaL;
import llua.State;
import llua.Convert;
#end

#if LEATHER
import states.PlayState;
import game.Conductor;
import modding.scripts.languages.HScript;
#end

#if (PSYCH && PSYCHVERSION >= "0.7")
#if LUA_ALLOWED
import psychlua.FunkinLua;
import psychlua.HScript as FunkinHScript;
#end
#end

import modcharting.Modifier;
import modcharting.PlayfieldRenderer;
import modcharting.NoteMovement;
import modcharting.ModchartUtil;

import openfl.events.Event;
import openfl.events.IOErrorEvent;

using StringTools;

//for lua and hscript
class ModchartFuncs
{
    public static function loadLuaFunctions(#if (PSYCH && PSYCHVERSION >= "0.7") funkin:FunkinLua #end)
    {
        #if PSYCH
        #if LUA_ALLOWED
        #if !(PSYCHVERSION >= "0.7")
        for (funkin in PlayState.instance.luaArray)
        {
            #if hscript
            funkin.initHaxeModule();
            #end
        #end
            Lua_helper.add_callback(funkin.lua, 'startMod', function(name:String, modClass:String, type:String = '', pf:Int = -1){
                startMod(name,modClass,type,pf);

                PlayState.instance.playfieldRenderer.modifierTable.reconstructTable(); //needs to be reconstructed for lua modcharts
            });
            Lua_helper.add_callback(funkin.lua, 'setMod', function(name:String, value:Float){
                setMod(name, value);
            });
            Lua_helper.add_callback(funkin.lua, 'setSubMod', function(name:String, subValName:String, value:Float){
                setSubMod(name, subValName,value);
            });
            Lua_helper.add_callback(funkin.lua, 'setModTargetLane', function(name:String, value:Int){
                setModTargetLane(name, value);
            });
            Lua_helper.add_callback(funkin.lua, 'setModPlayfield', function(name:String, value:Int){
                setModPlayfield(name,value);
            });
            Lua_helper.add_callback(funkin.lua, 'setModBackLayer', function(name:String, id:String){
                setModBackLayer(name, id);
            });
            Lua_helper.add_callback(funkin.lua, 'addPlayfield', function(?x:Float = 0, ?y:Float = 0, ?z:Float = 0){
                addPlayfield(x,y,z);
            });
            Lua_helper.add_callback(funkin.lua, 'removePlayfield', function(idx:Int){
                removePlayfield(idx);
            });
            Lua_helper.add_callback(funkin.lua, 'tweenModifier', function(modifier:String, val:Float, time:Float, ease:String, ?tag:String = null){
                tweenModifier(modifier,val,time,ease,null,tag);
            });
            Lua_helper.add_callback(funkin.lua, 'tweenModifierSubValue', function(modifier:String, subValue:String, val:Float, time:Float, ease:String, ?tag:String = null){
                tweenModifierSubValue(modifier,subValue,val,time,ease,null,tag);
            });
            Lua_helper.add_callback(funkin.lua, 'setModEaseFunc', function(name:String, ease:String){
                setModEaseFunc(name,ease);
            });
            Lua_helper.add_callback(funkin.lua, 'set', function(beat:Float, argsAsString:String){
                set(beat, argsAsString);
            });
            Lua_helper.add_callback(funkin.lua, 'ease', function(beat:Float, time:Float, easeStr:String, argsAsString:String, ?tag:String = null){
                ease(beat, time, easeStr, argsAsString, null, tag);                
            });
            #if !(PSYCHVERSION >= "0.7") } #end
            
            #if (PSYCHVERSION >= "0.7")
                loadHaxeFunctions(funkin);
            #end
        #end
        #if !(PSYCHVERSION >= "0.7")
            #if hscript
            if (FunkinLua.hscript != null)
            {
                FunkinLua.hscript.variables.set('Math', Math);
                FunkinLua.hscript.variables.set('PlayfieldRenderer', PlayfieldRenderer);
                FunkinLua.hscript.variables.set('ModchartUtil', ModchartUtil);
                FunkinLua.hscript.variables.set('Modifier', Modifier);
                FunkinLua.hscript.variables.set('NoteMovement', NoteMovement);
                FunkinLua.hscript.variables.set('NotePositionData', NotePositionData);
                FunkinLua.hscript.variables.set('ModchartFile', ModchartFile);
            }
            #end
        #end
        #end
    }

    
    public static function loadHaxeFunctions(#if PSYCH funkin:FunkinLua#end)
        {
            #if (PSYCH && PSYCHVERSION >= "0.7")
            #if HSCRIPT_ALLOWED
            FunkinHScript.initHaxeModule(funkin);
    
            if (funkin.hscript != null)
            {
                #if (SScript >= "6.1.80")
                    funkin.hscript.setClass(Math);
                    funkin.hscript.setClass(PlayfieldRenderer);
                    funkin.hscript.setClass(ModchartUtil);
                    funkin.hscript.setClass(Modifier);
                    funkin.hscript.setClass(NoteMovement);
                    funkin.hscript.setClass(NotePositionData);
                    funkin.hscript.setClass(ModchartFile);
                #else
                    funkin.hscript.set('Math', Math);
                    funkin.hscript.set('PlayfieldRenderer', PlayfieldRenderer);
                    funkin.hscript.set('ModchartUtil', ModchartUtil);
                    funkin.hscript.set('Modifier', Modifier);
                    funkin.hscript.set('NoteMovement', NoteMovement);
                    funkin.hscript.set('NotePositionData', NotePositionData);
                    funkin.hscript.set('ModchartFile', ModchartFile);
                #end
            }
            #end
            #elseif LEATHER
            #end
        }
    #if (HSCRIPT_ALLOWED && PSYCH && PSYCHVERSION >= "0.7")
    public static function loadHScriptFunctions(parent:Dynamic)
    {
        #if HSCRIPT_ALLOWED
        parent.set('startMod', function(name:String, modClass:String, type:String = '', pf:Int = -1){
            startMod(name, modClass, type, pf);

            if (PlayState.instance == FlxG.state && PlayState.instance.playfieldRenderer != null)
            {
                PlayState.instance.playfieldRenderer.modifierTable.reconstructTable(); //needs to be reconstructed for lua modcharts
            }
        });
        parent.set('setMod', function(name:String, value:Float){
            setMod(name, value);
        });
        parent.set('setSubMod', function(name:String, subValName:String, value:Float){
            setSubMod(name, subValName,value);
        });
        parent.set('setModTargetLane', function(name:String, value:Int){
            setModTargetLane(name, value);
        });
        parent.set('setModPlayfield', function(name:String, value:Int){
            setModPlayfield(name,value);
        });
        parent.set('setModBackLayer', function(name:String, id:String){
            setModBackLayer(name, id);
        });
        parent.set('addPlayfield', function(?x:Float = 0, ?y:Float = 0, ?z:Float = 0){
            addPlayfield(x,y,z);
        });
        parent.set('removePlayfield', function(idx:Int){
            removePlayfield(idx);
        });
        parent.set('tweenModifier', function(modifier:String, val:Float, time:Float, ease:String, ?tag:String = null){
            tweenModifier(modifier,val,time,ease,null,tag);
        });
        parent.set('tweenModifierSubValue', function(modifier:String, subValue:String, val:Float, time:Float, ease:String, ?tag:String = null){
            tweenModifierSubValue(modifier,subValue,val,time,ease,null,tag);
        });
        parent.set('setModEaseFunc', function(name:String, ease:String, ?tag:String = null){
            setModEaseFunc(name,ease);
        });
        parent.set('setModValue', function(beat:Float, argsAsString:String){
            set(beat, argsAsString);
        });
        parent.set('easeModValue', function(beat:Float, time:Float, easeStr:String, argsAsString:String, ?tag:String = null){
            ease(beat, time, easeStr, argsAsString, null, tag);
        });
        #end
    }
    #end

    public static function startMod(name:String, modClass:String, type:String = '', pf:Int = -1, ?instance:ModchartMusicBeatState = null)
    {
        if (instance == null)
        {
            instance = PlayState.instance;
            if (instance.playfieldRenderer.modchart != null)
                if (instance.playfieldRenderer.modchart.scriptListen)
                {
                    instance.playfieldRenderer.modchart.data.modifiers.push([name, modClass, type, pf]);
                    trace(name,modClass,type,pf);
                }
        }

        if (instance.playfieldRenderer.modchart != null)
            if (instance.playfieldRenderer.modchart.customModifiers.exists(modClass))
            {
                var modifier = new Modifier(name, getModTypeFromString(type), pf);
                if (instance.playfieldRenderer.modchart.customModifiers.get(modClass).interp != null)
                    instance.playfieldRenderer.modchart.customModifiers.get(modClass).interp.variables.set('instance', instance);
                instance.playfieldRenderer.modchart.customModifiers.get(modClass).initMod(modifier); //need to do it this way instead because using current value in the modifier script didnt work
                //var modifier = instance.playfieldRenderer.modchart.customModifiers.get(modClass).copy();
                //modifier.tag = name; //set correct stuff because its copying shit
                //modifier.playfield = pf;
                //modifier.type = getModTypeFromString(type);
                instance.playfieldRenderer.modifierTable.add(modifier);
                return;
            }

		var mod = Type.resolveClass('modcharting.'+modClass);
		if (mod == null) {mod = Type.resolveClass('modcharting.'+modClass+"Modifier");} //dont need to add "Modifier" to the end of every mod
		if (mod == null && modClass.length > 0) {
			var cap = modClass.charAt(0).toUpperCase() + modClass.substr(1);
			mod = Type.resolveClass('modcharting.' + cap);
			if (mod == null) mod = Type.resolveClass('modcharting.' + cap + "Modifier");
		}
		if (mod == null) {
			switch (modClass.toLowerCase()) {
				case 'copystrum' | 'copystrummodifier':
					mod = Type.resolveClass('modcharting.CopyStrumModifier');
				case 'copysprite' | 'copyspritemodifier' | 'copynote' | 'copynotemodifier':
					mod = Type.resolveClass('modcharting.CopySpriteModifier');
				case 'settween' | 'settweenmodifier':
					mod = Type.resolveClass('modcharting.SetTweenModifier');
				case 'camera' | 'cameramodifier':
					mod = Type.resolveClass('modcharting.CameraModifier');
				case 'colorfill' | 'colorfillmodifier':
					mod = Type.resolveClass('modcharting.ColorFillModifier');
				case 'colorfillrainbow' | 'colorfillrainbowmodifier':
					mod = Type.resolveClass('modcharting.ColorFillRainbowModifier');
				case 'sustainconnect' | 'sustainconnectmodifier':
					mod = Type.resolveClass('modcharting.SustainConnectModifier');
			}
		}

		if (mod != null)
		{
			var modType = getModTypeFromString(type);
			var modifier:Modifier = cast Type.createInstance(mod, [name, modType, pf]);
			instance.playfieldRenderer.modifierTable.add(modifier);
		}
    }
    public static function getModTypeFromString(type:String)
    {
        var modType = ModifierType.ALL;
        switch (type.toLowerCase())
        {
            case 'player':
                modType = ModifierType.PLAYERONLY;
            case 'opponent':
                modType = ModifierType.OPPONENTONLY;
            case 'lane' | 'lanespecific':
                modType = ModifierType.LANESPECIFIC;
        }
        return modType;
    }

    public static function setMod(name:String, value:Float, ?instance:ModchartMusicBeatState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modchart != null)
            if (instance.playfieldRenderer.modchart.scriptListen)
            {
                instance.playfieldRenderer.modchart.data.events.push(["set", [0, value+","+name]]);
            }
        if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
            instance.playfieldRenderer.modifierTable.modifiers.get(name).currentValue = value;
    }
    public static function setSubMod(name:String, subValName:String, value:Float, ?instance:ModchartMusicBeatState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modchart != null)
            if (instance.playfieldRenderer.modchart.scriptListen)
            {
                instance.playfieldRenderer.modchart.data.events.push(["set", [0, value+","+name+":"+subValName]]);
            }
        if (instance.playfieldRenderer.modifiers.exists(name)) {
            var mod = instance.playfieldRenderer.modifiers.get(name);
            subValName = mod.normalizeSubModName(subValName);
            if (mod.subValues.exists(subValName))
                mod.subValues.get(subValName).value = value;
            else
                mod.subValues.set(subValName, new Modifier.ModifierSubValue(value));
            mod.onSubModEvent(subValName, value, 0, 'linear', Modifier.beat);
        }
    }
   // Puts a cameramodifier's render layer behind an object by id/name
    // (characters, stage groups, lua sprites, camGame or camHUD objects...).
    // Uses the same slot as the "layer" subvalue (subValues.get('layer').name),
    // so it matches what events/editor write. Pass "" to clear.
    public static function setModBackLayer(name:String, id:String, ?instance:ModchartMusicBeatState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modifiers.exists(name))
        {
            var mod = instance.playfieldRenderer.modifiers.get(name);
            var camMod = Std.downcast(mod, Modifier.CameraModifier);
            if (camMod != null)
            {
                if (id == '')
                {
                    camMod.layerId = null;
                    if (mod.subValues.exists('layer'))
                        mod.subValues.get('layer').name = null;
                }
                else
                {
                    camMod.layerId = id;
                    if (mod.subValues.exists('layer'))
                        mod.subValues.get('layer').name = id;
                }
            }
        }
    }
    public static function setModTargetLane(name:String, value:Dynamic, ?instance:ModchartMusicBeatState = null)
        {
        if (instance == null)
            instance = PlayState.instance;

        if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
        {
            var mod = instance.playfieldRenderer.modifierTable.modifiers.get(name);

            if (Std.isOfType(value, Array))
            {
                var arr:Array<Dynamic> = cast value;
                if (arr.length == 1) {
                    mod.targetLane = Std.int(arr[0]);
                    mod.targetLanes = null;
                } else {
                    mod.targetLanes = [for (v in arr) Std.int(v)];
                    mod.targetLane = Std.int(arr[0]);
                }
            }
            else
            {
                mod.targetLane = Std.int(value);
                mod.targetLanes = null;
            }
            instance.playfieldRenderer.modifierTable.reconstructTable();
        }
    }
    public static function setModPlayfield(name:String, value:Int, ?instance:ModchartMusicBeatState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
            instance.playfieldRenderer.modifierTable.modifiers.get(name).playfield = value;
    }
    public static function addPlayfield(?x:Float = 0, ?y:Float = 0, ?z:Float = 0, ?instance:ModchartMusicBeatState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        instance.playfieldRenderer.addNewPlayfield(x,y,z);
    }
    public static function removePlayfield(idx:Int, ?instance:ModchartMusicBeatState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        instance.playfieldRenderer.playfields.remove(instance.playfieldRenderer.playfields[idx]);
    }

    public static function tweenModifier(modifier:String, val:Float, time:Float, ease:String, ?instance:ModchartMusicBeatState = null, ?tag:String = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        instance.playfieldRenderer.modifierTable.tweenModifier(modifier, val, time, ease, Modifier.beat, tag);
    }

    public static function tweenModifierSubValue(modifier:String, subValue:String, val:Float, time:Float, ease:String, ?instance:ModchartMusicBeatState = null, ?tag:String = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        instance.playfieldRenderer.modifierTable.tweenModifierSubValue(modifier, subValue, val, time, ease, Modifier.beat, tag);
    }

    public static function setModEaseFunc(name:String, ease:String, ?instance:ModchartMusicBeatState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
        {
            var mod = instance.playfieldRenderer.modifierTable.modifiers.get(name);
            if (Std.isOfType(mod, EaseCurveModifier))
            {
                var temp:Dynamic = mod;
                var castedMod:EaseCurveModifier = temp;
                castedMod.setEase(ease);
            }
        }
    }
    static var _modShiftCounters:Map<String, Int> = new Map<String, Int>();

    public static function resetShiftCounters():Void {
        _modShiftCounters.clear();
    }

    static function _nextShiftStep(modName:String, explicitStep:Int):Int {
        if (explicitStep >= 0)
            return explicitStep;
        var curVal:Null<Int> = _modShiftCounters.get(modName);
        var cur:Int = (curVal != null) ? curVal : 0;
        _modShiftCounters.set(modName, cur + 1);
        return cur;
    }

    public static function set(beat:Float, argsAsString:String, ?instance:ModchartMusicBeatState = null, stepIndex:Int = -1)
    {
        if (instance == null)
        {
            instance = PlayState.instance;
            if (instance.playfieldRenderer.modchart != null)
                if (instance.playfieldRenderer.modchart.scriptListen)
                {
                    instance.playfieldRenderer.modchart.data.events.push(["set", [beat, argsAsString]]);
                }
        }
        var args = ModchartUtil.splitArgs(argsAsString);
        var capturedStep:Int = stepIndex;

        instance.playfieldRenderer.eventManager.addEvent(beat, function(arguments:Array<String>) {
            for (i in 0...Math.floor(arguments.length/2))
            {
                var name:String = Std.string(arguments[1 + (i*2)]).trim();
                var rawValue:String = Std.string(arguments[0 + (i*2)]).trim();
                var useStep:Int = _nextShiftStep(name, capturedStep);
                var value:Float = ModchartUtil.resolveNumeric(rawValue, beat, useStep);
                // alias: the engine registers the camera modifier as "cameramodifier"
                if (name == 'camera' && !instance.playfieldRenderer.modifierTable.modifiers.exists(name))
                    name = 'cameramodifier';
                if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
                {
                    var mod = instance.playfieldRenderer.modifierTable.modifiers.get(name);
                    mod.currentValue = (Math.isNaN(value) ? 0 : value);
                    mod.onEvent(mod.currentValue, 0, "linear", beat);
                }
                else 
                {
                    var subModCheck = name.split(':');
                    if (subModCheck.length > 1)
                    {
                        var modName = subModCheck[0];
                        var subModName = subModCheck[1];
                        if (modName == 'camera' && !instance.playfieldRenderer.modifierTable.modifiers.exists(modName))
                            modName = 'cameramodifier';
                        if (instance.playfieldRenderer.modifierTable.modifiers.exists(modName))
                        {
                            var mod = instance.playfieldRenderer.modifierTable.modifiers.get(modName);
                            subModName = mod.normalizeSubModName(subModName);
                            var subVal = mod.subValues.get(subModName);
                            if (subVal == null)
                            {
                                subVal = new Modifier.ModifierSubValue(0.0);
                                mod.subValues.set(subModName, subVal);
                            }
                            if (Math.isNaN(value))
                                subVal.name = rawValue; // non-numeric: a named/id subvalue (e.g. camera layer)
                            else
                            {
                                subVal.value = value;
                                subVal.name = null;
                            }
                            mod.onSubModEvent(subModName, (Math.isNaN(value) ? 0 : value), 0, 'linear', beat);
                        }
                    }
                }
                    
            }
        }, args);
    }
    public static function ease(beat:Float, time:Float, ease:String, argsAsString:String, ?instance:ModchartMusicBeatState = null, ?tag:String = null, stepIndex:Int = -1):Void
    {
        if (instance == null)
        {
            instance = PlayState.instance;
            if (instance.playfieldRenderer.modchart != null)
                if (instance.playfieldRenderer.modchart.scriptListen)
                {
                    instance.playfieldRenderer.modchart.data.events.push(["ease", [beat, time, ease, argsAsString, tag]]);
                }
        }
            
        if(Math.isNaN(time))
            time = 1;

        var args = ModchartUtil.splitArgs(argsAsString);

        var func = function(arguments:Array<String>) {
            var durationInSeconds:Float = 0;
            if (time > 0) {
                durationInSeconds = (ModchartUtil.getTimeFromBeat(beat + time) - ModchartUtil.getTimeFromBeat(beat)) * 0.001;
                if (durationInSeconds <= 0)
                    durationInSeconds = time * Conductor.crochet * 0.001;
                if (durationInSeconds <= 0)
                    durationInSeconds = 0.001;
            }
            
            for (i in 0...Math.floor(arguments.length/2))
            {
                var name:String = Std.string(arguments[1 + (i*2)]).trim();
                var rawValue:String = Std.string(arguments[0 + (i*2)]).trim();
                var useStep:Int = _nextShiftStep(name, stepIndex);
                var parsedValue:Float = ModchartUtil.resolveNumeric(rawValue, beat, useStep);
                var value:Float = Math.isNaN(parsedValue) ? 0 : parsedValue;
                var subModCheck = name.split(':');
                if (subModCheck.length > 1)
                {
                    var modName = subModCheck[0];
                    var subModName = subModCheck[1];
                    if (modName == 'camera' && !instance.playfieldRenderer.modifierTable.modifiers.exists(modName))
                        modName = 'cameramodifier';
                    var subVal:Dynamic = null;
                    if (instance.playfieldRenderer.modifierTable.modifiers.exists(modName))
                    {
                        var mod = instance.playfieldRenderer.modifierTable.modifiers.get(modName);
                        subModName = mod.normalizeSubModName(subModName);
                        subVal = mod.subValues.get(subModName);
                        if (subVal != null && Math.isNaN(parsedValue))
                        {
                            // non-numeric: a named/id subvalue (e.g. camera:layer = "dad")
                            subVal.name = rawValue;
                            subVal.value = 0;
                            continue;
                        }
                        instance.playfieldRenderer.modifierTable.tweenModifierSubValue(modName, subModName, value, durationInSeconds, ease, beat, tag);
                    }
                }
                else
                {
                    if (name == 'camera' && !instance.playfieldRenderer.modifierTable.modifiers.exists(name))
                        name = 'cameramodifier';
                    instance.playfieldRenderer.modifierTable.tweenModifier(name, value, durationInSeconds, ease, beat, tag);
                }
                
            }
        };
        instance.playfieldRenderer.eventManager.addEvent(beat, func, args, time > 0 ? 1 : 0);
    }
    
}
