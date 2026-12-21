# Online Gallery

A first-person 3D gallery that runs in the browser, and an editor to build exhibitions.

## Files

- `index.html`: the gallery visitors walk through
- `editor.html`: the private editor (open it on your GitHub Pages address, for example `.../editor.html`)
- `exhibition.json`: your exhibition (rooms, works, texts). The editor writes this file.
- `art`, `music`, `video`, `models`: your image, sound, video and 3D files
- `GLTFLoader.js`: loads 3D models
- `ROADMAP.md`: the plan

- https://breakinxd.github.io/online-gallery/
- https://breakinxd.github.io/online-gallery/editor.html

## Controls

- W A S D: walk (Shift to walk faster). Mouse: look around. Touch screens: drag to look, use the buttons to walk.
- Click a work: open its label. Esc: close it and release the mouse.
- M: show or hide the map. N: turn the music off and on.

## Using the editor

1. Open `editor.html` on your site. It loads `exhibition.json`.
2. Drag rooms on the floor plan and set their width, length, height and colour. Choose a wall and floor style for each room: paint, plaster, brick, concrete, tiles, wood, or your own image (put the image in `art` and type its file name). With a pattern or image the colour tints it.
   Add doorways with the **Doorway tool**: click on a wall, and the room next door gets a matching doorway. Click a doorway again to remove it. **Connect touching rooms** adds doorways wherever a room touches another one. A red doorway means something does not match.
   Give each room as many speakers as you like (**Add speaker**). Drag a speaker on the plan, set its playlist, loudness and how far it carries.
3. Add works and fill in their details. Type the file name of the image, video or model, for example `art/my-picture.jpg`.
4. Press **Preview** to walk through your draft. Your draft is kept in this browser while you work.
5. Press **Save file**, then upload the downloaded `exhibition.json` to your GitHub repo (**Add file > Upload files**) to publish it.

## Things you can set by hand in exhibition.json

Rooms: `speakers` (a list like `[{"x":6,"z":-5,"music":["music/a.mp3"],"volume":1,"range":14}]`, an empty list means a silent room), `wall` and `floor` (a style name), `floorColor`, `wallImage`, `floorImage`, `wallScale`, `floorScale` (metres per tile), `text` (`{"title":"..","body":"..","wall":"left","at":0}`), `model` (a room made in Blender, for example `"models/room-hall.glb"`), `baked`.

Works: `type` (`photo`, `video` or `sculpture`), `img` / `video` / `model`, `h` (height on the wall) or `size` (sculpture height), `sound` (video), `spin` (sculpture). Images, videos and 3D models only load on your GitHub Pages address, not when you double-click `index.html`.

## Tips

- Images: about 1600 pixels on the long side, JPG, under 1 MB. Video: MP4 (H.264), under about 20 MB. Music: MP3, a few MB.
- Only use music, images and models you made or have the licence to use on a public website.
- Rooms made in Blender: export a `.glb` (glTF Binary, no compression) and keep the walls and doorways where they are.
