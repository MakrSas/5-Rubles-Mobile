package game.objects.transitions;

/** Keep the sticker transition selected through the outgoing state change. */
class RublesTransition
{
    public static function useStickers()
    {
        var transition = game.Main.transition;
        var stickers = Type.getClassName(StickersTransition);
        flixel.addons.transition.FlxTransitionableState.skipNextTransIn = false;
        flixel.addons.transition.FlxTransitionableState.skipNextTransOut = false;
        trace("Selecting sticker transition: " + stickers);
        if (transition.curTransition == stickers) return;
        var previous = transition.curTransition;
        transition.curTransition = stickers;
        StateTransition.finishCallback = () -> transition.curTransition = previous;
    }
}
