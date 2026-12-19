# Online Gallery (demo)

A first-person 3D gallery that runs in the browser. Walk around and click a painting to see its label (title, artist, year, medium, description, price, contact).

## Files

- `index.html`: the gallery itself
- `exhibition.js`: the list of paintings (the file you edit)
- `art/`: your image files
- `ROADMAP.md`: the plan, piece by piece

## Controls

- W A S D: walk (Shift to walk faster)
- Mouse: look around (touch screens: drag to look, use the ▲ ▼ buttons to walk)
- Click a painting: open its label
- Esc: close the label and release the mouse
- M: show or hide the floor plan map
- N: turn the music off and on (there is also a button under the room name)

## Rooms

The rooms and doorways are listed in `ROOMS` at the top of `exhibition.js`. Each room has a position (`x`, `z`), a size (`w`, `d`), a wall colour and its doors. To add a room, copy a line, change its name and position so it touches another room, and give both rooms a door in the shared wall. Then use `room:'your-id'` in a painting to hang it there.

## Music

Every room has a speaker. The closer you are to it, the louder it is, and it fades out as you walk away. Without any setup you hear a soft generated test sound.

To use your own music, put MP3 files in the `music` folder and add a playlist to the room in `exhibition.js`, for example `music:['music/hall-1.mp3','music/hall-2.mp3']`. The tracks play one after another. Use `music:false` for a silent room. Only use music you made or have the licence to use on a public website. Keep each file small (a few MB). Like images, music only works on your GitHub Pages link, not when you double-click `index.html`.

## Photographs, video and sculptures

Add `type:` to a line in `exhibition.js`:

- `type:'photo'` shows the image with a white mat, like a framed photograph.
- `type:'video'` shows a screen. Add `video:'video/your-clip.mp4'` (MP4, H.264, under about 20 MB). It plays when you are near it. Add `sound:true` if you want its sound, which gets quieter with distance.
- `type:'sculpture'` puts an object on a plinth. Use `model:'models/your-sculpture.glb'` (export a .glb from Blender), `x` and `z` (metres from the room centre), `size` (height in metres) and `spin:true` to turn it slowly. Without a model you see a test shape.

Click any of them to read the label. Like images, these only load on your GitHub Pages link.

## Exhibition text and suggested path

In `exhibition.js`:

- `EXHIBITION` holds the title, subtitle and intro paragraphs shown on the entrance screen, and `path`, the order of rooms you suggest. The path is drawn as a blue dotted line on the map, and the room name shows what comes next.
- Each room in `ROOMS` can have `text:{title:'..', body:'..'}`, a wall text written on its wall. Add `wall:'left'` and `at:0` to choose where it hangs.

## Add your own artwork

1. Resize your image to about 1600 pixels on the long side (JPG, under 1 MB).
2. Put it in the `art` folder, for example `art/slow-tide.jpg`.
3. In `exhibition.js`, add `img:'art/slow-tide.jpg',` to that painting's line.
4. Upload the changed files to GitHub. The frame fits the image shape automatically.

Images only load from a web address, so test on your GitHub Pages link. If you double-click `index.html` on your computer, the placeholders show instead.

## Put it on GitHub

Repository page > **Add file > Upload files**, drag in the files and the `art` folder, then **Commit changes**. A file with the same name replaces the old one.

## Live link (GitHub Pages)

Settings > Pages > Branch `main`, `/ (root)`, Save. The gallery is at `https://YOUR-USERNAME.github.io/online-gallery/`.
