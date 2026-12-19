package game.states;

import game.backend.system.states.MusicBeatState;
import flixel.FlxG;

/** Freeplay's direct return state. The menu is created only when the player leaves it. */
class RublesFreeplayHost extends MusicBeatState
{
    var openDiscord:Bool = false;

    public function new()
    {
        super(null, false);
    }

    override function create()
    {
        super.create();
        openSubState(new FreeplayStateRubles(
            () -> FlxG.signals.postUpdate.addOnce(() -> {
                if (openDiscord) FreeplayStateRubles.requestDiscordOnMenu();
                MusicBeatState.switchState(new MusicBeatState("MenuState"));
            }),
            () -> openDiscord = true
        ));
    }
}
