package game.objects.transitions;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.util.FlxColor;
import game.backend.system.Paths;
import game.objects.transitions.StickersTransition.StickerInfo;

/** The 1.5 script redirects sticker transitions to the animated tape transition. */
@:access(flixel.FlxCamera)
class TapeTransition extends StateTransition
{
    var camera:FlxCamera;
    var sprites:FlxTypedGroup<FlxSprite>;
    var rows:Array<TapeRow> = [];
    var vignette:FlxSprite;
    var elapsed:Float = 0;
    var switchTime:Float = 0;
    var info:StickerInfo;

    @:allow(game.objects.transitions.TransitionsGroup)
    function new(group:TransitionsGroup)
    {
        camera = new FlxCamera(0, 0, FlxG.initialWidth, FlxG.initialHeight);
        camera.bgColor = FlxColor.TRANSPARENT;
        sprites = new FlxTypedGroup<FlxSprite>();
        sprites.camera = camera;
        super(group);
        addChild(camera.flashSprite);
        game.Main.mainInstance.onFinalDraw.add(drawTape);
    }

    function drawTape()
    {
        if (!visible) return;
        // Each strip is clipped before it is rotated. Drawing all stickers
        // into one camera lets them spill into the adjacent strips.
        for (row in rows) row.drawStrip();
        camera.clearDrawStack();
        camera.canvas.graphics.clear();
        sprites.draw();
        camera.render();
    }

    function rebuild()
    {
        sprites.clear();
        for (row in rows) row.destroy();
        rows = [];
        if (vignette != null) vignette.destroy();
        info = new StickerInfo(StickersTransition.currentStickersFolder);
        var names:Array<String> = [];
        for (pack in info.getStickersPacks(StickersTransition.currentStickerPack))
            if (pack != null) for (name in pack) if (!names.contains(name)) names.push(name);
        if (names.length == 0) throw "Tape transition has no stickers";
        // The original adds the six camera sprites during construction.
        // Its shuffled array is used separately when scheduling playback.
        for (index in 0...6)
        {
            var row = new TapeRow(info.folderName, names, index * 122 + FlxG.random.float(-5, 5), index % 2 == 1);
            rows.push(row);
            addChild(row.camera.flashSprite);
        }
        var playbackOrder = rows.copy();
        FlxG.random.shuffle(playbackOrder);
        var previous = 0;
        var delay = 0.0;
        for (row in playbackOrder)
        {
            row.delay = delay;
            previous = FlxG.random.int(1, 3, [previous]);
            delay += previous / 24;
        }
        setChildIndex(camera.flashSprite, numChildren - 1);
        vignette = new FlxSprite(0, 0, Paths.image("transitionSwag/tape/vignette"));
        vignette.setGraphicSize(FlxG.initialWidth, FlxG.initialHeight);
        vignette.updateHitbox();
        vignette.scrollFactor.set();
        vignette.alpha = 0;
        sprites.add(vignette);
    }

    override function start(?onComplete:()->Void, duration:Float, isTransIn:Bool)
    {
        if (!isTransIn || rows.length == 0) rebuild();
        _onComplete = onComplete;
        _duration = Math.max(duration, FlxMath.EPSILON);
        this.isTransIn = isTransIn;
        active = true;
        visible = true;
        elapsed = 0;
        switchTime = 0;
        var end = 0.0;
        for (row in rows) end = Math.max(end, row.delay);
        end += 2 / 24;
        for (row in rows)
        {
            row.started = false;
            row.begin = isTransIn ? end - row.delay : row.delay;
            row.showFrame(isTransIn ? 8 : -1, 0);
        }
        switchTime = end + (isTransIn ? 9 : 8) / 24;
        resizeTape();
    }

    override function onResize(width:Int, height:Int)
    {
        if (visible) resizeTape();
    }

    function resizeTape()
    {
        // The atlas and roll paths use the original 1280-wide stage. The
        // same rows survive the switch between wide gameplay and a 16:9 menu.
        final scale = FlxG.scaleMode.scale;
        if (scale.x <= 0 || scale.y <= 0) return;
        scaleX = FlxG.scaleMode.gameSize.x / (FlxG.initialWidth * scale.x);
        scrollRect = new openfl.geom.Rectangle(0, 0, FlxG.initialWidth * scale.x, FlxG.initialHeight * scale.y);
        camera.onResize();
        camera.updateFlashSpritePosition();
    }

    override function update()
    {
        if (!active || !visible) return;
        elapsed += FlxG.elapsed;
        // TapeTransition.update (1.5, 0x1408e3374). Keep the peak across the state switch.
        vignette.alpha += FlxG.elapsed * (isTransIn ? -1.5 : 1.5);
        camera.update(FlxG.elapsed);
        for (row in rows)
        {
            if (elapsed < row.begin) continue;
            if (!row.started)
            {
                row.started = true;
                game.mobile.haptics.HapticUtil.vibrate(0, 0.01, 0.125);
                var sound = isTransIn ? "strech_On" : "strech_Off";
                var channel = FlxG.sound.play(Paths.sound("stickersounds/lenta/" + sound), 0.9);
                #if FLX_PITCH
                if (channel != null) channel.pitch = FlxG.random.float(0.925, 1.075);
                #end
            }
            var tick = Std.int((elapsed - row.begin) * 24);
            row.showFrame(isTransIn ? 8 - tick : Std.int(Math.min(8, tick)), isTransIn ? 2 - tick % 3 : tick % 3);
        }
        if (elapsed >= switchTime) finish();
    }

    override function onStateSwitched()
    {
        if (!visible) return;
        if (flixel.addons.transition.FlxTransitionableState.skipNextTransOut)
        {
            visible = false;
            flixel.addons.transition.FlxTransitionableState.skipNextTransOut = false;
        }
        else start(null, StateTransition.transTime * 1.1, true);
    }
}

@:access(flixel.FlxCamera)
private class TapeRow
{
    public var parts:Array<FlxSprite> = [];
    public var camera(default, null):FlxCamera;
    public var delay:Float = 0;
    var bg:FlxSprite;
    var roll:FlxSprite;
    public var begin:Float;
    public var started:Bool;
    var decals:Array<TapeDecal> = [];
    var y:Float;
    var x:Float;
    var flipped:Bool;
    var tilt:Float;

    public function new(folder:String, names:Array<String>, y:Float, flipped:Bool)
    {
        this.y = y;
        this.flipped = flipped;
        x = FlxG.random.float(-5, 5);
        tilt = FlxG.random.float(-3, 3);
        camera = new FlxCamera(0, 0, FlxG.initialWidth + 204, 212, 1);
        camera.bgColor = FlxColor.TRANSPARENT;
        bg = atlas("bg", "Danger lemta fnf");
        var pool = names.copy();
        FlxG.random.shuffle(pool);
        for (i in 0...8)
        {
            var name = pool.length >= 8 ? pool[i] : FlxG.random.getObject(pool);
            var decal = new TapeDecal(folder, name, (flipped ? 7 - i : i) * 180 - 118.4, -31.1);
            decals.push(decal);
            parts.push(decal.shadow);
            parts.push(decal.sprite);
        }
        roll = atlas("roll", "Dangerfunkin");
        for (s in parts)
        {
            s.scrollFactor.set();
            s.flipX = flipped;
            s.camera = camera;
        }
    }

    function atlas(file:String, prefix:String):FlxSprite
    {
        var s = new FlxSprite();
        s.frames = Paths.getSparrowAtlas("transitionSwag/tape/" + file);
        s.frame = s.frames.getByName(prefix + "0000");
        parts.push(s);
        return s;
    }

    function place(s:FlxSprite, px:Float, py:Float)
    {
        s.setPosition(px + 102, py + 57);
    }

    public function drawStrip()
    {
        final scale = FlxG.scaleMode.scale;
        camera.onResize();
        camera.flashSprite.x = (FlxG.initialWidth * 0.5 + x) * scale.x;
        camera.flashSprite.y = (y + 49) * scale.y;
        camera.flashSprite.rotation = tilt;
        camera.clearDrawStack();
        camera.canvas.graphics.clear();
        for (s in parts) if (s.visible) s.draw();
        camera.render();
    }

    public function showFrame(f:Int, rollFrame:Int)
    {
        for (s in parts) s.visible = f >= 0;
        if (f < 0) return;
        var q = f / 8;
        var t = q - 1;
        var offset = (flipped ? 140 : -140) * (t * -2.70158 - 1.70158) * t * t;
        // Flixel offsets are subtracted from the position when drawing.
        var rollX = (flipped ? -700.9 : 1310.5)
            - (0.5 - Math.cos(q * Math.PI) * 0.5) * (flipped ? -1846.3 : 1846.3);
        bg.frame = bg.frames.getByName("Danger lemta fnf000" + f);
        roll.frame = roll.frames.getByName("Dangerfunkin000" + rollFrame);
        place(bg, -84.2, -56.65);
        place(roll, rollX, -61.4);
        var edge = rollX + 677 / 2;
        for (d in decals)
        {
            var dx = d.x - offset;
            var shadowX = dx + (flipped ? -8 : 8);
            d.sprite.visible = flipped ? dx <= edge : dx + d.sprite.width >= edge;
            d.shadow.visible = flipped ? shadowX <= edge : shadowX + d.shadow.width >= edge;
            place(d.sprite, dx, d.y);
            place(d.shadow, shadowX, d.y + 8);
        }
    }

    public function destroy()
    {
        final display = camera.flashSprite;
        if (display != null && display.parent != null) display.parent.removeChild(display);
        for (s in parts) s.destroy();
        camera.destroy();
        parts = [];
        decals = [];
    }
}

private class TapeDecal
{
    public var sprite:FlxSprite;
    public var shadow:FlxSprite;
    public var x:Float;
    public var y:Float;
    public function new(folder:String, name:String, x:Float, y:Float)
    {
        this.x = x - FlxG.random.float(-5, 5);
        this.y = y - FlxG.random.float(-5, 5);
        var graphic = Paths.image('transitionSwag/$folder/$name');
        sprite = new FlxSprite(0, 0, graphic);
        shadow = new FlxSprite(0, 0, graphic);
        for (s in [sprite, shadow])
        {
            s.width = s.height = 150;
            s.centerOffsets();
            s.centerOrigin();
        }
        sprite.angle = FlxG.random.float(-8, 8);
        shadow.angle = sprite.angle;
        shadow.color = FlxColor.BLACK;
        shadow.alpha = 0.4;
    }
}
