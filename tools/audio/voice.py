#!/usr/bin/env python3
"""Lists Marigold's radio lines for tools/elevenlabs.py: the file name comes from the exact words on screen (Sfx.voice_path), so a line that
is rewritten in the game must be rewritten here and recorded again. Run: tools/audio/voice.py && tools/elevenlabs.py tts tools/audio/voice.json"""
import hashlib, json, os
HERE = os.path.dirname(os.path.abspath(__file__))
SINK = " There is a blue hole on the shelf: the Sink. A cave team dived it in seventy-five. One of them went in on the last dive and never came up. Their line is still in it. It is on your map now."
LINES = [
    "Marigold to lander. You are down and level, seabed at 24 metres, pool open. Your air monitor is on the wall by the locker. Read it before anything else.",
    "Thirty-five kPa of oxygen and a third helium. Do not take that mix to the surface. The battery is small: half an hour of lamp and scrubber. Get a turbine in.",
    "That tank is all the oxygen you have until you make your own. Weeks of breathing if nothing leaks.",
    "Ore is on the reef you can see from the window. The smelter eats power, so smelt in batches.",
    "There it goes. That is the first machine down here you built yourself. Now run a cable to the battery.",
    "Power on the turbine. It stops at slack water, four times a day. Keep some battery for those.",
    "Oxygen of your own. That is the lander paid for.",
    "Bigger than the lander already.",
    "One more thing, for later." + SINK, "Marigold to lander." + SINK,
    "Trapped gas. Old pockets go stale: read the oxygen and CO2 before the helmet comes off.",
    "No daylight in there and no straight up. Turn back when a third of your gas is gone.",
    "Haldane has lights again, for the first time since 1976.",
    "Northline's old mining town is down on the plain at the foot of the slope. Shut since seventy-six. Your KESTREL people used it for spares.",
    "A part you could not have made. Hold it up to a finished machine that takes one, and swap it in.",
    "All of Haldane, lit. You can see it from the slope now, if you ever need the way back.",
    "A dry floor at the bottom of the slope. Put a bed and a bottle station in it and the deep is a short swim.",
    "Drawings keep for years in a sleeve. Whatever they show can be made at home now, given the parts.",
    "She runs. Take her out slowly.",
    "That is a whale. It takes the same road along the slope every few days. Leave it be and it will leave you be.",
    "We have that on our hydrophone too, every evening at six. The office says it is machinery on the old KESTREL cable.",
    "Northline wants us back in port ahead of the weather. They say a boat will come out for you next week. Keep the lander charged.",
    "Weather is coming early. We are leaving station now. The buoy will warn you before it reaches you. Marigold out.",
] + ["That %s is better than anything you can make. Unbolt it." % n for n in ("gearbox", "cell pack", "pump", "propeller", "motor")]
def spoken(t: str) -> str:
    for a, b in (("kPa", "kilopascals"), ("CO2", "C O two"), ("KESTREL", "Kestrel"), ("24 metres", "twenty-four metres"), ("1976", "nineteen seventy-six")): t = t.replace(a, b)
    return t
if __name__ == "__main__":
    json.dump({"voices": {"radio": {"id": "Xb7hH8MSUJpSbSDYk0k2", "stability": 0.6, "similarity": 0.75, "style": 0.05, "speed": 0.95, "seed": 24}},
        "items": [{"id": hashlib.md5(("Marigold:" + t).encode()).hexdigest()[:12], "text": spoken(t)} for t in LINES]}, open(os.path.join(HERE, "voice.json"), "w"), indent=0)
    print(len(LINES), "lines,", sum(map(len, LINES)), "characters")
