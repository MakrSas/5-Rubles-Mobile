package game.mobile.objects;

#if TOUCH_CONTROLS
import game.objects.FunkinSprite;
import game.backend.utils.CoolUtil;
import game.states.playstate.PlayState;

import flixel.graphics.FlxGraphic;
import flixel.group.FlxSpriteGroup;
import flixel.util.FlxColor;
import flixel.FlxG;

import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.geom.Matrix;

enum abstract HintStatus(Int) from Int to Int
{
	var RELEASED = 0;
	var PRESSED = 1;
}

class MobileHint extends FunkinSprite
{
	// 0 - Released | 1 - Pressed
	static final HINT_ALPHA:Array<Float> = [0.00001, 0.3];

	public var status:HintStatus = HintStatus.RELEASED;

	public var noteIndex:Int;

	public function new(x:Float = 0, y:Float = 0, width:Int, height:Int, color:FlxColor, noteIndex:Int):Void
	{
		super(x, y);

		this.alpha = HINT_ALPHA[1];
		this.noteIndex = noteIndex;
		this.loadGraphic(createHintGraphic(width, height, color));
	}

	public override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		final game = PlayState.instance;
		if (game == null || !(@:privateAccess game.startedCountdown) || game.paused || game.endingSong) return;
		final target = game.playerStrums.members[noteIndex];
		if (target == null) return;

		// Twist applies baseScale only while drawing the receptor. Follow its
		// visible bounds when applying V-Slice's FunkinHint dimensions.
		if (game.arrowControls)
		{
			final pixel = PlayState.isPixelStage;
			final w = target.width * target.baseScale;
			final h = target.height * target.baseScale;
			// FunkinHint follows the receptor at 1.35x width. Twist scales the
			// receptor only during drawing, so use its visible center here.
			final center = target.x + target.width / 2;
			final halfWidth = w * 1.35 / 2 + (pixel ? 93.05 / 2 : 0);
			final pixelOffset = pixel ? 43.265 : 0;
			var left = center - halfWidth - pixelOffset;
			var right = center + halfWidth - pixelOffset;
			// Wide displays and narrow skins can still leave a gap. Extend
			// only the facing edges to share 16 units around the midpoint.
			final lanes = game.playerStrums.members;
			final prev = noteIndex > 0 ? lanes[noteIndex - 1] : null;
			final nextLane = lanes[noteIndex + 1];
			if (prev != null)
				left = Math.min(left, (center + prev.x + prev.width / 2) / 2 - 8);
			if (nextLane != null)
				right = Math.max(right, (center + nextLane.x + nextLane.width / 2) / 2 + 8);
			setSize(right - left, h * 8 + (pixel ? 118 : 0));
			setPosition(left,
				target.y + (target.height - h) / 2 - 220 - (pixel ? 57.65 : 0));
			alpha = 0;
		}

		// A lane stays held until its last finger leaves. Sliding between lanes
		// releases the old direction and presses the new one on the same frame.
		var held = false;
		var freshPress = false;
		final inputCamera = game.camControls;
		for (touch in FlxG.touches.list)
		{
			if (touch.pressed && !touch.overlaps(game.mobilePause, game.camControls)
				&& touch.overlaps(this, inputCamera))
			{
				held = true;
				if (touch.justPressed)
				{
					freshPress = true;
					break;
				}
			}
		}
		#if mobile_test
		if (FlxG.mouse.pressed && !FlxG.mouse.overlaps(game.mobilePause, game.camControls)
			&& FlxG.mouse.overlaps(this, inputCamera))
		{
			held = true;
			freshPress = freshPress || FlxG.mouse.justPressed;
		}
		#end
		final next = held ? HintStatus.PRESSED : HintStatus.RELEASED;
		// FunkinButton.updateStatus also dispatches a new tap on an occupied lane.
		if (next != status || (game.arrowControls && freshPress))
		{
			status = next;
			handleInput(noteIndex, !held);
		}
		if (!game.arrowControls)
			alpha = CoolUtil.fpsLerp(alpha, HINT_ALPHA[status], 0.3, elapsed);
	}

	// Taken from https://github.com/FunkinDroidTeam/Funkin/blob/develop/source/funkin/mobile/ui/FunkinHitbox.hx
	// - sector
	private function createHintGraphic(width:Int, height:Int, color:FlxColor = 0xFFFFFFFF):FlxGraphic
	{
		var matrix:Matrix = new Matrix();
		matrix.createGradientBox(width, height, 0, 0, 0);

		var shape:Shape = new Shape();
		shape.graphics.beginGradientFill(RADIAL, [color, color], [0, 1], [60, 255], matrix, PAD, RGB, 0);
		shape.graphics.drawRect(0, 0, width, height);
		shape.graphics.endFill();

		var graphicData:BitmapData = new BitmapData(width, height, true, 0);
		graphicData.draw(shape, true);
		return FlxGraphic.fromBitmapData(graphicData, false, null, false);
	}

	@:access(game.states.playstate.PlayState)
	private static function handleInput(noteIndex:Int, shouldRelease:Bool = false):Void
	{
		if (shouldRelease)
			PlayState.instance.keyReleased(noteIndex);
		else
			PlayState.instance.keyPressed(noteIndex);
	}
}

class MobileHitbox extends FlxTypedSpriteGroup<MobileHint>
{
	static final NOTE_COLORS:Array<FlxColor> = [FlxColor.PURPLE, FlxColor.CYAN, FlxColor.LIME, FlxColor.RED];

	var hintWidth:Int = Math.floor(FlxG.width / 4);

	public function new(x:Float = 0, y:Float = 0)
	{
		super(x, y);

		createHitbox();
	}

	private function createHitbox():Void
	{
		for (i in 0...4)
		{
			final hint:MobileHint = new MobileHint(hintWidth * i, 0, hintWidth, FlxG.height, NOTE_COLORS[i], i);
			add(hint);
		}
	}
}
#end
