# Broomball

A free 3D broomball game for Windows and Android. Five on five on ice, in shoes, with brooms and a ball. It plays like a hockey console game, but by broomball rules: the red line is offside, two-minute penalties, 3 on 3 overtime.

![A game under way](docs/pictures/play.jpg)

## Download
**[Get the newest version](../../releases/latest)**. What's new in every version: [PATCH_NOTES.md](PATCH_NOTES.md).

| | File | How |
|---|---|---|
| Windows 10 or 11 | `Broomball.exe` | Double-click it. Nothing to install. If Windows warns about an unknown app: More info > Run anyway. |
| Android 8 or newer | `Broomball.apk` | Open it on the phone. Android asks once if it may install apps from that place. |
| Android, if the screen stays black | `Broomball-backup.apk` | The same game with simpler graphics. |

It's free, with no ads and no accounts. To update, download the new file. Your season, teams and settings stay.

## What's in it
- Men's, women's or mixed: eight clubs with a team of each. Mixed has no hitting, like the real thing.
- Solo against the computer on Easy, Medium or Hard, a season with playoffs, and a weekend tournament.
- Online or on the same Wi-Fi with up to ten people, against each other or on the same team. Phones and PCs mix.
- Two to four players on one PC.
- Your own players and teams: faces (also from a photo), jerseys, logos.
- Body checks, penalties and a penalty box, face-offs, line changes, pulled goalies, and fights if you want them. Hitting can be turned off.
- Keep your best plays, and on a PC save them as videos to share.
- Five rinks: a big arena, an old small-town rink, one outside on a lake, and two real ones, St. Claude and Minnedosa.
- 21 teams, 13 of them real prairie clubs: St. Claude Stallions, Odessa Bandits, Estevan Raiders, Bruno Axemen, Tenby Stingers, Norgate Storm, Riding Mountain Roughnecks, Haywood Nomads, Gold Diggers (women), Dauphin Clippers, McCreary Missing Link, Team Manitoba and Glenella Jokers.

| | |
|---|---|
| ![The lake rink](docs/pictures/lake.jpg) | ![The old rink](docs/pictures/old.jpg) |
| ![In front of the net](docs/pictures/net.jpg) | ![Main menu](docs/pictures/menu.jpg) |

## Controls
Press Esc (or Start, or the pause button on a phone) in a game for the full list. On PC you can change the keys and buttons in Settings > Controls.

| | Keyboard and mouse | Gamepad | Phone |
|---|---|---|---|
| Run, sprint | W A S D, Shift | Left stick, LB | Left thumb, past the ring |
| Shoot | Left click, hold for a power shot | Right stick | Shoot, hold for a power shot |
| Pass | Right click | RT | Pass |
| Scoop it over someone | Space | RB | Scoop |
| Hit | Left click | Right stick forward | Hit |
| Dive | F | B | Dive |
| Face-off | Right click as the ball drops | RT | Pass |

## More to know
In a game, **L** sends the next line on and **G** takes your goalie off for an extra player (or puts them back in).

**Season** in the main menu: play every team once, then the playoffs. It saves after every game in `%LOCALAPPDATA%\BroomballGame\season.json`. **Weekend Tournament** is the same idea in five games at most (`tournament.json`). A game you leave early doesn't count, so you can play it again.

Your lines are above your player's name. When the bar goes orange, press **L**.

**Your own sounds:** the same way, in a folder called `sounds`. `SOUNDS.md` lists the names.

**Announcer:** Settings has Play-by-Play, Big Moments and Off. It's a computer voice. He knows the clubs' players and about 200 common last names; anybody else is the number on their shirt.

**Your own music:** make a folder called `music` in `%LOCALAPPDATA%\BroomballGame` and put .mp3, .ogg or .wav files in it. They play at whistles. Start a file's name with `menu` for behind the menus, or with `goal` or `break` to use it for goals or half time. Volume is in Settings.

In practice, **G** switches the power shot (drive or golf swing), **H** switches the shot tendency (saved in `settings.json` in the same folder as the sliders).

**Tab** opens the gameplay sliders. They save by themselves to `%LOCALAPPDATA%\BroomballGame\tuning.json`. Delete that file, or press "Reset to Default", to undo.

## On an Android phone
Left thumb runs, and sprints past the ring. The buttons on the right say what they do. Simple controls are on to start with: three big buttons, and the rest happens by itself. Set Controls to Advanced, on the pause screen or in Settings, to get every button (then hold Kick and let go for a hand pass). The pause button shows all the controls.
The season, teams and settings on the phone are its own; they don't move over from the PC. Button sizes and places: `data/phone.json`.

## Making your own players and teams
**Create** in the main menu. Changes save when you press Done (or Esc). They're kept in `%LOCALAPPDATA%\BroomballGame\created.json`; copy that file to move them to another PC.
A player can join whichever team you pick, one team only, or sit out. Online, your friend's players and teams come along.
**A face from a photo:** on the Body page press "Import Face Photo", pick a photo (or take one, on a phone), and drag the dots onto the eyes, nose, mouth, chin and the edges of the face. Straight on and in even light works best. On the PC you can also drop the photo on the window. Only a small cut-out of the face is kept, on this device; friends online see the usual face. Ask people first.
Under **My Teams** you can change all ten players and the goalie, the jersey and the logo. A team with both men and women on it plays mixed games, without hitting. For the logo you can use your own picture (.png, .jpg, .webp or .bmp): pick a file, or drop it on the window. A friend you play online will see it.

## Two to four players on one PC
**Local Multiplayer** in the main menu. Up to four people, each with a gamepad; one of you can use the keyboard. Gamepads are found when you plug them in and everybody gets one. Change who uses what with the arrows, and press the button beside it to change teams. Not sure which gamepad is which? Press a button on it and its player lights up. Hitting and the location are the ones you last picked for a quick game.

## Playing online
Up to ten people, each on their own phone or PC. Everybody needs the same version of the game.
1. One picks **Online Multiplayer > Host Game**.
2. On the same Wi-Fi (or on that phone's hotspot) the others pick **Online Multiplayer** and find it under **Games on Your Wi-Fi**. Not on the same Wi-Fi: send them the code shown, they type it in and press **Join**.
3. Everybody can change sides. The one who started it can move anyone by pressing their name, or pick how people are split under **Teams**, and presses **Start** when all are in.

The one who started it picks men's, women's or mixed and their own team, and the first person on the other side picks the other one. Teams you made yourself come along when you join.

It plays like a game on your own. Pausing stops it for everybody, and anyone can carry on or skip a replay. If somebody leaves, the computer has their player and they can come back for the next game. Type your name at the top of the **Online Multiplayer** page.

If the game isn't in the list, type the address shown on the first one's screen (like `192.168.1.50`). Phones and PCs mix.

If the code doesn't work: turn off any VPN, or both use Tailscale and type the address instead of the code. If Windows asks about the firewall, allow private networks.

## Changing things
- Teams and players: `data/teams.json`. Rules and penalties: `data/rules.json`. Computer players: `data/ai.json`. Online: `data/online.json`. Season: `data/season.json`. Goal celebrations: `data/celebrations.json`. Both PCs need the same files to play together.
- Colours, light and crowd size: `data/looks.json`.
- Brooms, shoes and helmets: `data/gear.json`. Creator limits and colours: `data/creator.json`.
- Every number: `data/balance.json`. How each shooter misses: `data/shooters.json`. All text: `data/text.json`. Sounds: replace a `.wav` in `assets/sounds` with the same name.

## For building
- Tests: `tests/run.sh` (Git Bash, about a minute). Pictures: see the top of `tests/capture.gd` and `tests/moves.gd`.
- Build: `.\build.ps1` makes the exe and both APKs. `.\build.ps1 -Install` also puts the normal APK on a phone connected by USB.
- `python tools/gen_arena_art.py` (ice, signs), `python tools/gen_look.py` (textures) and `python tools/gen_sounds.py` remake those files. Bodies, gear and the building: `tools/blender/README.md`.
- Announcer: what he says is in `data/announcer.json`, `python tools/gen_voice.py` makes the sounds (what it needs is at the top of that file).
- Music: `tools/gen_music.py` makes takes (needs the StableAudio project), `tools/finish_music.py` trims and levels the chosen ones.
- After changing the player models, run `tools/smooth_backs.gd` again (see the top of the file), or names and numbers wrinkle.
- Who made what: `CREDITS.md`.
- `sim/` is the game with no graphics; `view/` shows it.

## About
A hobby project, made with [Godot](https://godotengine.org). Thirteen teams have the name, colours and logo of real clubs, and two rinks are drawn after real ones. That's a fan's nod: the logos belong to the clubs, and the clubs and towns have nothing to do with this game. All players, sponsors, brands and other teams are made up; a name that matches a real person is a coincidence. Who made what: [CREDITS.md](CREDITS.md). Found a bug? Open an issue.
