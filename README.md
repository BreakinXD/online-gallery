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

## Rooms

The rooms and doorways are listed in `ROOMS` at the top of `exhibition.js`. Each room has a position (`x`, `z`), a size (`w`, `d`), a wall colour and its doors. To add a room, copy a line, change its name and position so it touches another room, and give both rooms a door in the shared wall. Then use `room:'your-id'` in a painting to hang it there.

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
