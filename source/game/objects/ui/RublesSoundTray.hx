package game.objects.ui;

#if FLX_SOUND_SYSTEM
import flixel.FlxG;
import flixel.math.FlxMath;
import flixel.system.ui.FlxBaseSoundTray;
import game.backend.system.Paths;
import game.backend.utils.CoolUtil;
import openfl.display.Bitmap;
import openfl.utils.Assets;

/** The volume panel and fifteen bars used by the 1.5 build. */
class RublesSoundTray extends FlxBaseSoundTray
{
    var bars:Array<RublesVolumeBar> = [];

    public function new()
    {
        super();
        _width = 419;
        _defaultScale = 1;
        countOfBars = 15;
        addChild(new Bitmap(Assets.getBitmapData(Paths.getPath("images/soundTray/bg.png")), null, true));
        for (i in 0...countOfBars)
        {
            final bar = new RublesVolumeBar(i);
            bar.x = 125 + 11 * i;
            bar.y = 31 - bar.height;
            bars.push(bar);
            addChild(bar);
        }
        y = -96;
        alpha = 0;
        updateBars();
    }

    function updateBars()
    {
        final count = globalVolumeCount;
        for (i in 0...bars.length) bars[i].show(i < count);
    }

    override function show(up:Bool = false, ?forceSound:Bool = true)
    {
        final changed = globalVolumeCount != _lastVolumeCount || forceSound;
        super.show(up, forceSound);
        if (changed) updateBars();
    }

    override function update(ms:Float)
    {
        final elapsed = ms / 1000;
        if (_timer >= 0)
        {
            _timer -= elapsed;
            y = CoolUtil.fpsLerp(y, 0, 0.4, elapsed);
        }
        else if (y > -96)
        {
            y = CoolUtil.fpsLerp(y, -96, 0.14, elapsed);
            if (y <= -96) active = visible = false;
        }
        alpha = FlxMath.bound(1 - Math.abs(y) / 96, 0, 1);
        for (bar in bars) bar.updateAnimation(ms);
    }
}

private class RublesVolumeBar extends Bitmap
{
    var animating = false;
    var animationTime:Float = 0;

    public function new(index:Int)
    {
        super(Assets.getBitmapData(Paths.getPath('images/soundTray/bars/$index.png')), null, true);
        visible = false;
    }

    public function show(value:Bool)
    {
        if (visible == value) return;
        if (animating) y += 1.5;
        y -= 1.5;
        visible = value;
        animating = true;
        animationTime = 0;
    }

    public function updateAnimation(ms:Float)
    {
        if (!animating) return;
        animationTime += ms;
        if (animationTime >= 1000 / 24)
        {
            y += 1.5;
            animating = false;
        }
    }
}
#end
