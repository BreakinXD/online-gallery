# Online Gallery (demo)

A first-person 3D gallery that runs in the browser. This demo has one room and eight placeholder paintings. Click a painting to see its label (title, artist, year, medium, description, price, contact).

## Run it

Open `index.html` in Chrome, Firefox, Edge or Safari. You need an internet connection, because the 3D library (Three.js) loads from a CDN.

## Controls

- W A S D: walk (Shift to walk faster)
- Mouse: look around (touch screens: drag to look, use the ▲ ▼ buttons to walk)
- Click a painting: open its label
- Esc: close the label and release the mouse

## Change the paintings

Open `index.html` and edit the `ART` list near the top of the script. Each painting has a title, artist, year, medium, description, price, contact, size (`w`, `h` in metres), the `wall` it hangs on (`back`, `front`, `left`, `right`) and its position `at` along that wall.

The artwork is drawn by code for now. Real image support comes in a later step.

## Put it on GitHub

1. Sign in at github.com and click **New repository**. Name it `online-gallery` and create it.
2. On the new repository page, click **uploading an existing file**.
3. Drag `index.html` and `README.md` into the page, then click **Commit changes**.

## Get a live link (GitHub Pages)

1. In the repository, open **Settings > Pages**.
2. Under **Branch**, choose `main` and `/ (root)`, then click **Save**.
3. After a minute or two, your gallery is live at `https://YOUR-USERNAME.github.io/online-gallery/`.

## Next steps

1. Load real paintings from image files, with a Blender-made room (exported as glTF)
2. Weekly submissions and voting
3. Gallery rentals and payments
4. Music, then multiplayer and chat
