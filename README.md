[README.md](https://github.com/user-attachments/files/37019774/README.md)
<p align="right"><strong>English</strong> · <a href="README.ru.md">Русский</a></p>

<h1 align="center">
  <img src="view/title_art/trollbound.png" alt="Trollbound" width="420">
</h1>

<p align="center">
  <strong>Every hit on the gate earns the Troll gold. Every repair buys the Humans time.</strong>
</p>

<p align="center">
  Asymmetric RTS · 2–7 players · LAN and direct IP · English and Russian
  <br>
  Version 0.9.2 · Godot 4.8 · GDScript
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#multiplayer">Multiplayer</a> ·
  <a href="#controls">Controls</a> ·
  <a href="#development">Development</a>
</p>

**Trollbound** is a real-time strategy game where one player hunts the rest. On the smallest map, the Humans have **45 seconds** to find a hill, build a Town Hall and block the only way up. The Troll sees nothing until the countdown ends. Then the hunt begins.

| Humans · 1–6 players | Troll · 1 player |
| :--- | :--- |
| [![A builder inside a hilltop fortress with a Town Hall and towers overlooking the gate](docs/defense-en.jpg)](docs/defense-en.jpg) | [![The Troll on the ramp outside the same gate](docs/siege-en.jpg)](docs/siege-en.jpg) |
| Hire lumberjacks, mine crystals and decide where to spend your next payout. Can your engineers hold the gate long enough for your soldiers to raid the Troll Camp? | Scout the hills and pick a weak gate. Use the gold you earn to upgrade your camp and buy artifacts that counter the defenders’ towers. Return to the campfire to heal. |

*The same fortress from both sides of the gate. Click either staged in-game screenshot for a full-size view.*

## How to win

**Humans win** by killing the Troll or destroying the Troll Camp. When the Troll commits to a siege, the other players have an opening to strike back.

**The Troll wins** by eliminating every builder and Hero. Destroying all Town Halls also wins the match once every surviving builder has built one and no Human Hero remains alive.

Gates have 15 upgrade levels. Even the strongest gate carries a risk for the defenders. Every time you repair it, the Troll can earn gold by dealing that damage again. A **Frost Tower** slows the Troll’s attacks and cuts into that income. An **Arcane Tower** drains the mana the Troll needs for abilities.

> **Out early?** Stick around as a spectator. An ally can invite you back as a Hero, or the Troll can offer you command of the pack as the Wolf Pack Leader. You choose whether to accept.

## Quick start

Use **Godot 4.8 Standard** to run the game from source. The project uses the Forward+ renderer.

1. Clone the repository or download and extract the ZIP.
2. In the Godot Project Manager, import [project.godot](project.godot).
3. Wait for the assets to finish importing, then press **F5**. If the main menu opens in Russian, click **English** in the top-right corner.

If `godot` is on your PATH, you can also launch the game from a terminal.

```sh
git clone https://github.com/AndreiDukhov/Trollbound.git
cd Trollbound
godot --headless --path . --import
godot --path .
```

### Try both sides in one match

Open **Solo Mode**, pick **Oaklands** and choose **Human**. Enable **Test mode** to give both sides maximum starting resources, then click **Start match**.

Build a Town Hall (`6`), block the ramp with a gate (`7`) and place a tower behind it (`5`). Once the hunt begins, press **Tab** to take control of the Troll. Walk back up the same ramp. Watch for the moment the gate comes into view, then check your gold before and after a few hits.

Solo Mode has no bots. You can switch sides with **Tab** even when Test mode is off.

## Multiplayer

Everyone needs the same game version. One player hosts the match.

1. **Host** — Open **LAN Game → Create server**. Name the room and optionally set a password. Under **Match rules**, choose the player limit, preparation time and starting resources.
2. **Join** — Open **LAN Game → Refresh**, select the room and click **Join**.
3. **Vote** — Wait for everyone to join. Pick your color, preferred role and map, then click **Confirm vote**. Once everyone confirms, the lobby locks and a five-second countdown begins.

The game picks one Troll at random from the volunteers. If nobody volunteers, everyone enters the draw. The map with the most votes wins. Ties are settled randomly among the leading maps.

| Map | Size in tiles | Default preparation time |
| :--- | ---: | ---: |
| Oaklands | 112 × 112 | 45 s |
| Heather Vale | 168 × 168 | 55 s |
| Northern Passes | 208 × 208 | 65 s |

<details>
<summary><strong>Can’t find the room?</strong></summary>

Choose **Join by IP** in the server browser or **Multiplayer** in the main menu. On the same LAN, enter the host computer’s local IPv4 address (for example, `192.168.1.42`) and the room’s port. Use `127.0.0.1` only when running both copies on the same computer.

| Purpose | Default port |
| :--- | :--- |
| Gameplay over ENet | UDP 7350 |
| LAN server discovery | UDP 7360 |

If joining by IP works but the list stays empty, check that your firewall allows the game on your local network and that your router allows devices to communicate with each other.

</details>

## Controls

| Default input | Action |
| :--- | :--- |
| **Left-click** / **Right-click** | Select / issue an order. You can also right-click the minimap to move |
| **Shift** / **Backspace** | Queue an order / clear the queue |
| **A** / **S** | Attack-move / stop |
| **9** | Open the Human build menu or the Troll skill menu |
| **5** / **6** / **7** | Build a tower / Town Hall / gate |
| **R** / **8** | Rotate a building before placement / toggle a gate |
| **F1** / **Space** | Focus on your character / jump to the last event |
| **F2** | Open the tech tree |
| **Middle mouse drag** / **Scroll wheel** | Pan / zoom |
| **N**, then **left-click** | Ping a location for your team |
| **Enter** | Open chat and choose **Team** or **All** |
| **Esc** | Go back or open the match menu |

## Development

| File | What it covers |
| :--- | :--- |
| [data/prototype.json](data/prototype.json) | Maps, building costs, stats and balance |
| [simulation/match_state.gd](simulation/match_state.gd) | Match simulation, combat, visibility and victory conditions |
| [network/lan_session.gd](network/lan_session.gd) · [lan_discovery.gd](network/lan_discovery.gd) | Multiplayer sessions, lobbies and server discovery |
| [view/menu.tscn](view/menu.tscn) · [match_view.gd](view/match_view.gd) | Main menu and match rendering |
| [view/game_bindings.gd](view/game_bindings.gd) · [data/en.po](data/en.po) | Input bindings and English localization |

After importing the assets, run the match rules and statistics checks from the project root.

```sh
godot --headless --path . --script res://tools/check_match_rules.gd
godot --headless --path . --script res://tools/check_match_stats.gd
```
