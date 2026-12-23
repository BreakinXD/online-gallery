# Roadmap (revised December 21, 2026)

The idea: a private editor where you build an exhibition (room sizes, walls, floors, where everything hangs), and a public gallery that loads the finished exhibition and runs well even on weak computers.

## Done: the walkable gallery (Phase A)
- [x] First-person walking, click a work to read its label
- [x] Real artwork from image files
- [x] Several rooms with doorways, wall collision, floor plan map
- [x] Music per room with speakers (louder when close), mute button
- [x] Photographs, video screens, sculptures (3D models)
- [x] Entrance text, wall texts, suggested path
- [x] Optional rooms made in Blender (kept as an extra, not required)
- [x] Whole exhibitions made in Blender: upload a `.glb`, then change sound, lamps and labels in the editor
- [x] Sculptures stand on the floor (a plinth is optional)

## Phase B: the private editor (runs in the browser, free, no server needed yet)
Rooms are rectangles joined by doorways. You edit on a top-down floor plan and test by walking in.
- [x] B1. Editor skeleton: floor plan view, drag rooms with snapping, set a room's width, length and height, doorway list with warnings, a form for works, save and load `exhibition.json`, the gallery reads that file, preview of your draft
- [x] B2. Walls and floors: doorway tool (click on a wall), rooms join automatically, wall and floor styles (presets, or your own image)
- [x] B3. Place works: drag works on the plan (paintings snap to walls, sculptures to the floor), add files from the editor, images are resized automatically, one zip to publish everything
- [x] B4. Speakers (several per room), plinth height, lighting fixtures, wall texts and the suggested path as a list
- [x] B5. "Walk in here" preview, start room, and a weight check that warns when the exhibition is too heavy for weak computers

## Phase C: fast on weak computers
- [x] C1. Shrinking images and 3D model textures (new and existing files), limits for videos, models and music, guidance for compressing video
- [x] C2. Quality setting (low, medium, high) chosen automatically for the device and lowered if it runs slowly, switch with Q, and a loading bar
- [x] C3. Lite mode: a simple page that lists the exhibition's works with their labels, for very old devices and phones
- [ ] C4. Test on an old laptop and an old phone, fix what is slow

## Phase D: accounts and cloud saving (needs a backend service)
- [x] D1. Sign up and log in
- [x] D2. Private workspace: your exhibitions are saved online, as drafts
- [x] D3. Publish: one public link per exhibition, with opening and closing dates
- [x] D4. Home screen: the main gallery, a feed of published galleries, and private galleries for invited people

## Phase E: artists, competition, rentals
- [x] E1. Artists upload their own work
- [x] E2. Guestbook and comments
- [x] E3. Weekly competition: submissions, 50% community votes, 50% jury votes, winners hang in the gallery, protection against fake accounts
- [ ] E4. Rent a gallery: small, medium, large, premium (limits on rooms, size and number of works), and a price to enter an exhibition. Sizes and limits are done, given by hand. Paying for them and for entry is not, because no payment provider is chosen yet

## Phase F: visitors together
- [x] F0. Minimal online: other visitors appear as stick figures with name tags (peer to peer, up to 12)
- [x] F1. More: nicer avatars, usernames that are checked, hide visitors, capacity limit per room (about 20)
- [x] F2. Text chat, invite friends, private rooms
- [x] F3. Artist talks and live events: one speaker with sound, up to 40 listeners, written questions

## Phase G: money and safety
- [ ] G1. Selling art with payments, small percentage for the platform
- [x] G2. Minimal avatar customization
- [ ] G3. Reporting, moderation, copyright rules, privacy policy. Built. The copyright and upload rules (`rules.html`) are a draft that the owner still has to approve

## What we sacrifice, on purpose
- No real shadows or reflections. Lights are decorative fixtures with a soft glow on the wall, not real lights.
- Rooms built in the editor are rectangles joined by doorways. Any other shape comes from Blender (Add a space from Blender).
- The editor is a floor plan with click and drag, not a full 3D editor.
- Few visitors per room, because multiplayer costs server money.

## Targets for weak computers
- The first page load under about 15 MB, images about 1600 pixels or smaller and under 300 KB each
- No more than about 4 real lights in a scene
- 3D models under 5 MB, with textures 1024 pixels or smaller
- Videos short and small (under about 20 MB)

## Open questions for later
- Which backend service to use (Phase D), and the monthly cost
- A domain name for the gallery
- Payment provider and the rules for selling art (Phase G)
- Copyright rules for what artists can upload
