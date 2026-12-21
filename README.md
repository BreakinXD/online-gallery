# Online Gallery

A first-person 3D gallery that runs in the browser, and an editor to build exhibitions.

## Files

- `index.html`: the gallery visitors walk through
- `editor.html`: the private editor (open it on your GitHub Pages address, for example `.../editor.html`)
- `exhibition.json`: your exhibition (rooms, works, texts). The editor writes this file.
- `art`, `music`, `video`, `models`: your image, sound, video and 3D files
- `GLTFLoader.js`: loads 3D models
- `ROADMAP.md`: the plan

## Controls

- W A S D: walk (Shift to walk faster). Mouse: look around. Touch screens: drag to look, use the buttons to walk.
- Click a work: open its label. Esc: close it and release the mouse.
- M: show or hide the map. N: turn the music off and on.

## Using the editor

1. Open `editor.html` on your site. It loads `exhibition.json`.
2. Drag rooms on the floor plan and set their width, length, height and colour. Choose a wall and floor style for each room: paint, plaster, brick, concrete, tiles, wood, or your own image (put the image in `art` and type its file name). With a pattern or image the colour tints it.
   Add doorways with the **Doorway tool**: click on a wall, and the room next door gets a matching doorway. Click a doorway again to remove it. **Connect touching rooms** adds doorways wherever a room touches another one. A red doorway means something does not match.
   Give each room as many speakers as you like (**Add speaker**). Drag a speaker on the plan, set its playlist, loudness and how far it carries.
3. Add works: **Add works from images...** makes one work per picture, resized to 1600 pixels and renamed for you. Or use **Add work** and **Choose file...** for an image, MP4 video or `.glb` model. Drag a work's dot on the plan to move it: paintings snap to the nearest wall, sculptures go anywhere on the floor. Music files can be added to a speaker with **Add music file...**.
   Files you add are kept in your browser, so **Preview** shows them before they are online.
4. Press **Preview** to walk through your draft. Your draft is kept in this browser while you work.
5. To publish, press **Download everything (zip)**. Unzip it, then in your GitHub repo choose **Add file > Upload files** and drag in everything from the unzipped folder (it contains `exhibition.json` and folders like `art`). Commit, wait two minutes, and your gallery is updated. After that you can press **I uploaded them** to clear the list.
   (**Save file** downloads only `exhibition.json`, for changes without new files.)

## More in the editor

- **Suggested path:** a list of rooms in the order you suggest. Move stops up and down, and see the blue dotted line on the plan. Choose which room visitors start in.
- **Wall text** for each room: a title and a text, on the wall and position you choose.
- **Lighting** for each room: none, ceiling panels, or spotlights above the works. These are decoration only, so they cost almost nothing. The gallery never uses more than 4 real lights, however many rooms you have.
- **Plinth height** for each sculpture (0 for none).
- **Walk in here:** opens the preview inside the selected room, instead of at the start.
- **Check weight:** estimates how much a visitor has to download at the start, lists your largest files, and tells you what to shrink. The goal is under 15 MB, so weak computers and slow connections stay fast.

## Things you can set by hand in exhibition.json

Rooms: `speakers` (a list like `[{"x":6,"z":-5,"music":["music/a.mp3"],"volume":1,"range":14}]`, an empty list means a silent room), `lighting` (`panels` or `spots`), `wall` and `floor` (a style name), `floorColor`, `wallImage`, `floorImage`, `wallScale`, `floorScale` (metres per tile), `text` (`{"title":"..","body":"..","wall":"left","at":0}`), `model` (a room made in Blender, for example `"models/room-hall.glb"`), `baked`.

Exhibition: `start` (the id of the first room). Works: `plinth` (sculpture, in metres), `type` (`photo`, `video` or `sculpture`), `img` / `video` / `model`, `h` (height on the wall) or `size` (sculpture height), `sound` (video), `spin` (sculpture). Images, videos and 3D models only load on your GitHub Pages address, not when you double-click `index.html`.

## Tips

- Images: about 1600 pixels on the long side, JPG, under 1 MB. Video: MP4 (H.264), under about 20 MB. Music: MP3, a few MB.
- Only use music, images and models you made or have the licence to use on a public website.
- Rooms made in Blender: export a `.glb` (glTF Binary, no compression) and keep the walls and doorways where they are.
