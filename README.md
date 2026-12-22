# Online Gallery

A first-person 3D gallery that runs in the browser, and an editor to build exhibitions.

## Files

- `index.html`: the gallery visitors walk through
- `lite.html`: the simple version without 3D, for very old devices and phones
- `support.js`: checks if a browser can run the 3D gallery
- `editor.html`: the private editor (open it on your GitHub Pages address, for example `.../editor.html`)
- `exhibition.json`: your exhibition (rooms, works, texts). The editor writes this file.
- `art`, `music`, `video`, `models`: your image, sound, video and 3D files
- `GLTFLoader.js`: loads 3D models
- `net.js`: lets visitors see each other (loaded only when someone enters)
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

- **Sound through walls:** a slider in the Exhibition section. When a wall is between you and a speaker, the sound gets quieter and more muffled. Doorways let it through. 0% turns this off.
- **Shrink heavy files:** makes images smaller (resized to 1600 pixels, saved as JPG) and shrinks the textures inside 3D models to 1024 pixels. A model went from 6.1 MB to 1.8 MB this way, and it needs far less graphics memory. Then download the zip and upload it.
- **Limits:** files you add are checked. Videos, music and models over 25 MB are refused, because the GitHub website cannot upload them. Models over 20 MB are refused as too heavy. For videos, use a program like HandBrake (preset "Fast 720p30"), because a browser cannot compress video reliably.

## Quality and loading

- A loading bar shows how many images and models have loaded, on the start screen and as a thin line at the top of the screen afterwards. The Enter button is ready as soon as the rooms are built, and pictures appear as they arrive.
- **Quality** is Low, Medium or High, and the button in the top-left corner (or the **Q** key) switches between Auto, Low, Medium and High. The choice is remembered.
- **Auto** picks a level from the device (memory, processor cores, phone or computer, and the graphics chip), and a computer that only renders in software starts on Low. If the gallery then runs slowly for a few seconds, it lowers the quality by one step and says so.
- What changes: sharpness (render size), the number of real lights (4, 2 or 1), the glow behind spotlights, how close you must be for a video to play, how many other visitors are shown (12, 8 or 6), and how far you can see.
- You can share a link with a quality built in, for example `index.html?quality=low`.

## Simple version (lite mode)

`lite.html` is one plain page with the exhibition's works and labels: no 3D and no music. It reads the same `exhibition.json`, so there is nothing extra to edit.

- Browsers that cannot run the 3D gallery are sent there automatically. Everyone else can choose it with the **Simple version** link on the start screen. Phones that can run 3D still get the 3D gallery first.
- Rooms follow the suggested path and keep their wall colour and wall text. Rooms with no works and no wall text are left out.
- Pictures load as you scroll, and videos only when you press play. Sculptures show their label only, because a 3D model needs the 3D gallery.
- A `-` on a label (for example as the year) is left out.
- To see your draft this way, press **Preview** in the editor and then **Simple version**.

## Online visitors

When visitors enter, they type a name. Everyone who is in the gallery at the same time appears to the others as a stick figure with their name above the head, and the top-left corner shows how many people are online. In the editor, the Exhibition section has a switch to turn this off.

- It needs no server: visitors connect directly to each other (peer to peer) and find each other through free public trackers. `net.js` is the Trystero library (MIT licence) bundled into one file.
- Up to 12 people are shown at once. Visitors pass on who they can see, so everyone sees everyone even when some connections fail.
- Preview mode has its own separate room, so your private tests never show up in the public gallery.
- Good to know: connected visitors can technically learn each other's internet address (that is how direct connections work), names are not checked or moderated yet, and a few very strict networks (some offices and schools) block this kind of connection. Then the gallery simply works without other visitors.

## Things you can set by hand in exhibition.json

Rooms: `speakers` (a list like `[{"x":6,"z":-5,"music":["music/a.mp3"],"volume":1,"range":14}]`, an empty list means a silent room), `lighting` (`panels` or `spots`), `wall` and `floor` (a style name), `floorColor`, `wallImage`, `floorImage`, `wallScale`, `floorScale` (metres per tile), `text` (`{"title":"..","body":"..","wall":"left","at":0}`), `model` (a room made in Blender, for example `"models/room-hall.glb"`), `baked`.

Exhibition: `online` (`false` turns other visitors off), `trackers` (a list of tracker addresses, only for advanced use), `start` (the id of the first room), `wallSound` (0 to 1, default 0.5). Works: `plinth` (sculpture, in metres), `type` (`photo`, `video` or `sculpture`), `img` / `video` / `model`, `h` (height on the wall) or `size` (sculpture height), `sound` (video), `spin` (sculpture). Images, videos and 3D models only load on your GitHub Pages address, not when you double-click `index.html`.

## Tips

- Images: about 1600 pixels on the long side, JPG, under 1 MB. Video: MP4 (H.264), under about 20 MB. Music: MP3, a few MB.
- Only use music, images and models you made or have the licence to use on a public website.
- Rooms made in Blender: export a `.glb` (glTF Binary, no compression) and keep the walls and doorways where they are.
