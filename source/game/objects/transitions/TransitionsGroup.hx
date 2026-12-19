package game.objects.transitions;

import haxe.extern.EitherType;
import hscript.HScriptedClass;

typedef TransitionKey = EitherType<Class<StateTransition>, String>;

class TransitionsGroup extends openfl.display.Sprite
{
	public var members:Array<StateTransition>;
	public var curTransition(default, set):TransitionKey;
	public var checkIsUsing:(StateTransition, String) -> Bool;
	function set_curTransition(a:TransitionKey):TransitionKey
	{
		if (a is Class)
			a = Type.getClassName(a);
		if (a != curTransition)
		{
			for (i in members)
				i.isUsing = checkIsUsing(i, a);
			curTransition = a;
		}
		return curTransition;
	}

	@:allow(game.Main) function new()
	{
		super();
		checkIsUsing = (i, curTransition) -> {
			return (
				(i is HScriptedClass) ?
					Reflect.field(i, "_asc").name == curTransition
				:
					Type.getClassName(Type.getClass(i)) == curTransition
			);
		}
		// members = [new VanilaTransition()];
		members = [new VanilaTransition(this), new StickersTransition(this), new TapeTransition(this)];
		curTransition = Type.getClassName(Type.getClass(members[0]));
	}

	public function startTransition(?onComplete:()->Void, duration:Float, isTransIn:Bool)
	{
		// Built-in transitions have stable keys. Resolve them directly before
		// consulting the scripted-class matcher.
		var key = Std.string(curTransition);
		// The original global script redirects sticker requests to the tape.
		var selected:StateTransition = key == Type.getClassName(StickersTransition)
			|| key == Type.getClassName(TapeTransition) ? members[2]
			: key == Type.getClassName(VanilaTransition) ? members[0] : null;
		if (selected == null) for (i in members)
		{
			if (checkIsUsing(i, key))
			{
				selected = i;
				break;
			}
		}
		// A missing transition must still complete the state switch.
		selected ??= members[0];
		trace("Starting transition: " + curTransition + " (" + Type.getClassName(Type.getClass(selected)) + ")");
		try selected.start(onComplete, duration, isTransIn)
		catch (e:Dynamic)
		{
			trace("Transition failed: " + e);
			if (selected != members[0]) members[0].start(onComplete, duration, isTransIn);
			else if (onComplete != null) onComplete();
		}
	}
}
