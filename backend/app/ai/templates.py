"""Rule-based answers used when the AI is off, over its limit, or fails (H-AIX-4)."""

from typing import Any


def summary(session: dict[str, Any]) -> dict[str, Any]:
    """A plain summary built from the numbers, with no model involved."""
    minutes = round(int(session.get("focus_sec", 0)) / 60)
    target = int(session.get("target_min", 0))
    obs = [f"You focused for {minutes} of your planned {target} minutes."]
    if session.get("cues_shown"):
        obs.append(
            f"FocusFlow suggested a pause {session['cues_shown']} time(s); "
            f"you took {session.get('cues_accepted', 0)}."
        )
    if session.get("pulse_mean") is not None:
        obs.append(f"Your average camera pulse estimate was {round(session['pulse_mean'])} bpm.")
    sug = ["Try one round of 4-4 breathing before your next session."]
    if target and minutes >= target:
        sug.append("You hit your target. A short walk or stretch is a good next step.")
    else:
        sug.append("A shorter session next time can make the target easier to reach.")
    return {"headline": "Session complete", "observations": obs[:3], "suggestions": sug[:3]}


CHAT_FALLBACK = (
    "The AI coach isn't available right now. Meanwhile, a 4-4 breathing round or a "
    "two-minute stretch is a good reset."
)
