# Online Gallery

A first-person 3D gallery that runs in the browser, and an editor to build exhibitions.

## Files

- `index.html`: the home screen with all published galleries
- `gallery.html`: the gallery visitors walk through
- `lite.html`: the simple version without 3D, for very old devices and phones
- `support.js`: checks if a browser can run the 3D gallery
- `editor.html`: the private editor (open it on your GitHub Pages address, for example `.../editor.html`)
- `exhibition.json`: your exhibition (rooms, works, texts). The editor writes this file.
- `art`, `music`, `video`, `models`: your image, sound, video and 3D files
- `GLTFLoader.js`: loads 3D models
- `net.js`: connects visitors to each other (loaded only when someone enters)
- `visitors.js`: visitor names, looks and figures, the groups of 20, the chat and the friend rooms, used by `gallery.html`
- `talks.js`: planning talks (`my.html`), and speaking and listening (`gallery.html`)
- `my.html`: log in, and see, publish and delete your online exhibitions
- `privacy.html`: the privacy policy, which Google log in requires. Keep it true when the site starts keeping something new
- `report.html`: where visitors report a gallery, a work or a guestbook message
- `reports.html`: where the gallery owner sees the reports, and hides things or shows them again
- `rules.html`: the copyright and upload rules. Still a draft: remove the box at the top when the text is approved
- `works.html`: where artists upload their works and send them to an exhibition
- `compete.html`: the weekly competition: enter, vote, judge, see the winners, and run it
- `winners.js`: hangs the competition's winners in the main gallery
- `account.css`, `account.js`: the look and the small helpers shared by `my.html`, `works.html` and `compete.html`
- `files.js`: checks and shrinks files, used by the editor, `works.html` and `my.html`
- `config.js`: the address and public key of your Supabase project
- `cloud.js`: lists published galleries and opens them (`gallery.html?show=...`)
- `guestbook.js`: the guestbook, used by `gallery.html`, `lite.html` and `my.html`
- `supabase.js`: the Supabase library (version 2.121.0, MIT licence), used by the editor and `my.html`
- `supabase/schema.sql`: sets up the database and its privacy rules
- `ROADMAP.md`: the plan

**When you change** `config.js`, `cloud.js`, `support.js`, `files.js`, `guestbook.js`, `winners.js`, `visitors.js`, `talks.js`, `blender.js`, `account.js` or `account.css`: raise the number in `?v=12` behind these names in all `.html` files. Browsers keep files for about ten minutes, and without a new number a new page can run with an old script and get stuck.

## Controls

- W A S D: walk (Shift to walk faster). Mouse: look around. Touch screens: drag to look, use the buttons to walk.
- Esc: open the menu (chat, who is here, guestbook, music, map, quality), or close what is open. On a touch screen, use the **Menu** button.
- Click a work: open its label.
- M: show or hide the map. N: turn the music off and on. Q: change the quality. G: open the guestbook.
- O: see who is here, hide someone, or change your look. V: hide or show all other visitors.
- / (or T): chat with the other visitors. Esc closes the chat.
- L: listen to a talk, or free the mouse to use its buttons.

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
- **Quality** is Low, Medium or High, chosen in the menu (Esc), or with the **Q** key, which switches between Auto, Low, Medium and High. The choice is remembered.
- **Auto** picks a level from the device (memory, processor cores, phone or computer, and the graphics chip), and a computer that only renders in software starts on Low. If the gallery then runs slowly for a few seconds, it lowers the quality by one step and says so.
- What changes: sharpness (render size), the number of real lights (4, 2 or 1), the glow behind spotlights, how close you must be for a video to play, how many other visitors are drawn, nearest first (19, 14 or 8), and how far you can see.
- You can share a link with a quality built in, for example `gallery.html?quality=low`.

## Simple version (lite mode)

`lite.html` is one plain page with the exhibition's works and labels: no 3D and no music. It reads the same `exhibition.json`, so there is nothing extra to edit.

- Browsers that cannot run the 3D gallery are sent there automatically. Everyone else can choose it with the **Simple version** link on the start screen. Phones that can run 3D still get the 3D gallery first.
- Rooms follow the suggested path and keep their wall colour and wall text. Rooms with no works and no wall text are left out.
- Pictures load as you scroll, and videos only when you press play. Sculptures show their label only, because a 3D model needs the 3D gallery.
- A `-` on a label (for example as the year) is left out.
- To see your draft this way, press **Preview** in the editor and then **Simple version**.

## Online visitors

When visitors enter, they type a name and choose a look (skin, hair, clothes, colours, and glasses, a beret or a scarf). Everyone who is in the gallery at the same time appears to the others as a walking figure with their name above the head. **Online** in the menu (Esc) shows how many people are here and opens the list. In the editor, the Exhibition section has a switch to turn this off.

- Visitors connect directly to each other (peer to peer) and find each other through free public trackers. `net.js` is the Trystero library (MIT licence) bundled into one file.
- **Backup route:** some networks do not let two browsers connect directly, or block the trackers. If a Supabase project is set in `config.js`, those visitors reach each other through Supabase Realtime instead (nothing is stored, and no setup is needed as long as **Allow public access** is on in the project's Realtime settings, which is the default). They move a little less smoothly. Without a Supabase project they do not see each other. Everyone uses one Realtime connection, and says hello there now and then. Every step you take is only sent there while someone needs it. The free plan allows 200 connections at a time and 2 million messages a month: two people who can only meet this way use up to about 29,000 an hour while both walk all the time.
- **Groups of 20:** up to 20 people share a gallery. When it is full, the next visitor starts group 2 and is told so. Nobody is kept out, but people in different groups do not see each other. The limit is approximate, and people who are only connected by the backup route are not counted: if many people arrive in the same seconds, a group can end up one or two over or under. The number is `LIMIT` at the top of `visitors.js`.
- **Names are checked** before entering, and again by everyone who receives them: 2 to 16 characters, letters of any alphabet, no insults (an English list), and no names like Admin, Owner or Jury. A name that fails is shown as Guest. If two people use the same name, the later one gets a number, like Ana (2). Names are not reserved for an account, so a person can use your name when you are not there.
- **Hiding:** in the list you can hide one person or everyone. It changes only what you see. A person who reloads the page counts as new.
- Visitors pass on who they can see, so everyone sees everyone even when some connections fail. People you only see through others move a little less smoothly.
- **Chat:** press **/** (or **Chat** in the menu). Everyone in the same group can read a message. Messages go from browser to browser (or over the backup route) and are not saved, so newcomers do not see earlier ones. The editor has a switch to turn the chat off for an exhibition, and every visitor can turn it off for themselves.
- **Chat safety:** hiding a person also hides their messages, the earlier ones too. Links, email addresses and phone numbers are refused, except in private rooms. Insults become `***` (an English list, which will miss some). A person can send about 4 messages at once and then one every 3 seconds, and everyone's browser ignores people who send more. Messages are signed, so nobody can change them on the way or write as another visitor who is there.
- **What the chat cannot do:** without a server nobody can be thrown out or banned, not even by the gallery owner, and nobody checks the messages. A person who reloads the page counts as new.
- **Inviting friends:** open the menu, press **Online** and copy the invite link. It leads to the same group of 20. If that group is full, the friend lands in the next one and is told so.
- **Private rooms:** **Start a private room** there, or **Visit with friends only** on the start screen, makes a room with a secret link. Only people who have the link can come in. It is the same exhibition, without the other visitors. Anyone who gets the link can use it, so start a new room if it reached the wrong person. This is not the same as a private gallery, which decides who can see the exhibition at all.
- Preview mode has its own separate room, so your private tests never show up in the public gallery.
- Good to know: connected visitors can technically learn each other's internet address (that is how direct connections work), someone with technical skills can still send false visitors, and a few very strict networks (some offices and schools) may block the backup route too. Then the gallery simply works without other visitors.

## Accounts and online exhibitions

With a Supabase project connected, exhibitions can live in an account instead of in this repo. The exhibition in `exhibition.json` keeps working as before.

**Setting it up (once)**

1. In Supabase, open **SQL Editor**, paste all of `supabase/schema.sql` and press **Run**. Run it again whenever that file changes; it keeps your data. The oldest confirmed account becomes the gallery owner, and the result shows its email. If the result is empty, create your account on `my.html` first and run the file again.
2. Under **Authentication > URL Configuration**, set the Site URL to your `my.html` address and add the same address under Redirect URLs.
3. Put the Project URL and the publishable key (`sb_publishable_...`) in `config.js`. Never put a secret key (`sb_secret_...`) there.
4. Supabase's own emails (confirm an account, new password) only reach members of your Supabase team, and only a few per hour. Before other people sign up, connect a mail service under **Authentication > Emails > SMTP Settings**, or turn on Google log in (next step), which sends no emails.
5. For Google log in, open [Google Auth Platform](https://console.cloud.google.com/auth/overview), register the app with the audience **External**, fill in the home page and `privacy.html` addresses under **Branding**, and press **Publish app** under **Audience**. Under **Clients**, create a client of the type **Web application** and add the Callback URL that Supabase shows under **Authentication > Sign In / Providers > Google** as an authorized redirect URI. Then paste the client ID and client secret into that same Supabase page and switch Google on. Never put the client secret in this repo. The Google button appears on `my.html` by itself.

**Using it**

- Open `my.html` and create an account. **New exhibition** starts an empty one. To begin with this site's exhibition, open `editor.html` and press **Save a copy online**.
- **Save online** in the editor saves the exhibition and its files to your account. Only you can see it. If it was changed on another device in the meantime, the editor refuses to overwrite it.
- **Publish** in My exhibitions gives it one link, with an opening and a closing date if you like. Visitors see a copy from the moment you publish, so you can keep editing. Press **Publish latest version** to show your changes.
- Before the opening date and after the closing date, the link only shows the title and the date.

**The home screen**

- `index.html` shows the main gallery at the top, then the private galleries you are invited to, then all public galleries, newest first. More load as you scroll. Old links that start with `index.html?show=` still work.
- A gallery is listed as soon as it is published for everyone and open. Under **Publish settings** you choose its picture and the name visitors see below the title. Galleries published before the home screen existed have no picture until you save their settings once.
- The main gallery is this website's own exhibition (`exhibition.json`), until the gallery owner presses **Make main gallery** at one of their published exhibitions. If that one closes, the website's own exhibition is back.

**Private galleries**

- Under **Who can see it**, choose **Private** and enter the email addresses of the people you invite. They see it on the home screen after logging in with that address. Everyone else, also with the link, only reads that it is private.
- No email is sent, so send your guests the link yourself. To take someone off, delete their address and press **Save settings only**. Files they already opened can stay reachable for them for up to a day.
- Keep **Confirm email** on in Supabase (it is on by default). Without it, people could sign up with someone else's address and see what that person was invited to.

**Who can publish**

- Everyone with an account can make private drafts. Only the gallery owner and the people the owner approves can publish. Others press **Ask to publish**, and the owner approves them under **People** on `my.html`.
- Removing an approval also takes that person's published exhibitions offline. Their drafts stay.
- To let everyone publish without approval, set `anyone_can_publish` to `true` in the `limits` table in Supabase.

**Gallery sizes**

- An approved person gets a size, which limits what they can publish: Small, Medium, Large or Premium. People see what each size allows on `my.html` and ask for one there.
- As the gallery owner you pick the size and, if you like, its last day under **People** on `my.html`. After that day their galleries go offline by themselves and their drafts stay. Give them a new last day to bring the galleries back.
- **No limits** approves someone without a size. Everyone approved before sizes existed has this, so their galleries keep working. Your own account never has limits.
- The limits are checked when someone publishes. Galleries that are already online stay as they are, also when you pick a smaller size or lower the numbers.
- Change the numbers and prices under **Gallery sizes** on `my.html`. There are no payments yet: the prices are a note that only you can see.
- For an exhibition people pay to enter, there is no ticket sale yet. Until then you can make it private, take the money your own way, and invite each guest by email address.
- For later: a payment service switches a size on by filling in `approved`, `plan` and `plan_until` in the `publishers` table, with Supabase's secret key on a server, never on these pages.

**Works from artists**

1. On `my.html`, press **Invite artists** at an exhibition and send the link to your artists.
2. An artist opens the link, logs in, uploads an image, MP4 video or `.glb` model with its label, confirms that they may show it, and sends it. Images and model textures are shrunk like in the editor.
3. You open the exhibition in the editor and see the work under **Works from artists**. **Hang it** puts a copy in the selected room, with its label. **Decline** removes it from the list. Press **Save online**, and the artist sees that the work was accepted.

- An artist's works are private: only the artist and the owner of an exhibition they sent them to can see them.
- If an artist deletes a work you already hung, your exhibition keeps its copy. Delete the work in the editor to take it down.

**Guestbook**

- Every published gallery has one: press **Guestbook** (or G) in the 3D gallery, or scroll to the end of the simple version. This website's own exhibition (`exhibition.json`) has none, because it is not published from an account.
- Everyone who can visit the gallery can read it. Writing needs an account, with a name the person types and up to 1000 characters.
- People can remove their own messages. You can remove any message in your galleries, there or with **Guestbook** on `my.html`, which also works while a gallery is closed. The gallery owner (the first account) can also remove messages in other people's galleries, if they can visit them.
- Messages written while a gallery was private stay hidden from other visitors if you open it for everyone.
- One account can write 10 messages an hour (`comments_per_hour` in the `limits` table).

**Weekly competition**

1. Open `compete.html` while logged in as the gallery owner and press **Start the competition** under **Run the competition**. Nothing about it shows on the site before that.
2. A round takes works for one week, and visitors and the jury vote in the next. Rounds change at midnight on Monday, in the time zone of the browser you started it with. A new round starts every week, so while one is voted on, the next one takes works.
3. Add judges at any time with the email address of their account. They give each work a score from 1 to 10. Visitors have 3 votes each.
4. The 3 best works of a round hang in the main gallery, in an extra room called "Weekly winners" that is added by itself. The winners of the last 4 rounds stay there. The room does not show up in the editor or in the preview.

- Points: the work with the most votes gets all of the visitors' points, and the others their part of it. The jury's average scores count the same way, and both halves are added up. If only one side voted, that side decides alone.
- You can change the numbers and the day under **Settings**.
- Against fake accounts: voting needs a confirmed email address or Google log in, an account must be 24 hours old, each mailbox counts once (also `name+1@` and Gmail dots), and throwaway email services are blocked (table `competition_blocked_mail`). You see how many voters share one internet connection and can leave accounts out of the count.
- Votes are secret until the round is counted. After that the winners' numbers are public, and other artists only see their own.
- You see new works before the voting starts, and can take out what does not belong there, also later.
- An artist who deletes a work also takes it out of the competition and the main gallery.

**Talks**

- Press **Talks** at a published exhibition on `my.html`, and give the talk a title, a speaker, a time and a length. Visitors see it on the start screen, on the simple version, and (public galleries only, up to 14 days ahead) on the home screen.
- To speak, open the gallery while logged in and enter. From half an hour before the time, a panel shows **Start the talk**. The exhibition's maker can speak, and also the account with the speaker's email address, if you filled one in. In a private gallery that address must be on the guest list too.
- The microphone is off until the speaker presses **Turn the microphone on**, and pressing again lets go of it. The music and videos become quiet while the speaker talks. Speakers should wear headphones or keep their own music off.
- Visitors press **Listen** (or L). They hear the speaker everywhere in the gallery, in every group of 20 and in private rooms, and see the speaker's figure. They can send the speaker written questions that only the speaker sees. Listeners cannot speak.
- **At most 40 people listen at the same time** (`MOST` in `talks.js`), because the speaker's browser sends the sound to each listener itself. That takes about 2 Mbit/s of upload for 40 people. On a weak computer or a slow connection fewer people will fit. Listening is light.
- Talks are not recorded. The simple version announces them but cannot play them.
- Some strict networks (offices, schools, some mobile networks) block direct connections. Those visitors read that the speaker could not be reached. A paid or free-tier relay service would solve that and allow larger audiences.
- This website's own exhibition (`exhibition.json`) cannot have talks, only exhibitions that were published online.

**Reports and hiding**

- Everyone can report a gallery, a work, a talk or a guestbook message, also without an account: with **Report** in the guestbook, on the label of a work (3D and simple version), at a talk, and on the competition page.
- As the gallery owner you see the reports on `reports.html`. `my.html` shows how many are waiting. No email is sent, so look there now and then.
- **Hide** takes a work, a talk or a message off show, and ends a talk that is going on, and **Take the gallery down** a whole gallery. Nothing is deleted, and **Show again** brings it back. The maker sees on `my.html` or `works.html` that it is hidden, with your message if you wrote one, but not who reported it.
- Hiding a picture also hides the gallery's picture on the home screen, because that may show the same work. Its maker can choose another one.
- A hidden work stays hidden when its maker publishes again. Someone who uploads a changed copy, or makes a new exhibition with it, gets around that: take the gallery down, or remove the approval under **People**.
- You can look inside a private gallery only while the gallery or a work in it has an open report or is hidden.
- This website's own exhibition (`exhibition.json`) cannot be reported or hidden, except for the weekly winners in it. Change it in the editor.
- The chat between visitors is not stored, so you cannot see, remove or ban anything there.
- Against floods of reports there are limits per hour, in the `report_settings` table in Supabase.

**Good to know**

- Each account can have 5 exhibitions, 50 works and about 100 MB of files, and one file can be 25 MB. The first three are in the `limits` table in Supabase. A gallery size can come with more exhibitions and space.
- Someone who opened an exhibition can still open its files for up to a day after it closes, because file addresses last that long.
- The free Supabase plan pauses after a week without activity, allows 5 GB of downloads a month, and makes no backups.

## Exhibitions made in Blender

In the editor, under Rooms, press **Add a space from Blender...** and choose a `.glb` file. It can become the whole exhibition or stand next to your rooms. Visitors walk on the model itself: any shape, stairs, ramps and floors above each other.

1. Work in metres, with a real floor. Visitors are 1.75 m tall, climb steps up to 45 cm and need openings about 0.8 m wide.
2. Name objects so the gallery knows them: `Start` (an empty: visitors begin here and look along its Y arrow), `Speaker...`, `Art My title`, `Painting...`, `Photo...`, `Video...`, `Sculpture...` (works with a label), `Through...` (no collision), `Sky...` (background only). Custom properties called `title`, `artist`, `year`, `medium`, `desc`, `price` and `contact` fill in the label.
3. Point and spot lights become lamps. Area lights are not exported by Blender, and the sun is not used. Most materials keep only their colour, picture and glow. For the most beautiful light, bake it into the textures and tick **The light is baked** in the editor.
4. File > Export > glTF 2.0, format **glTF Binary (.glb)**, with **Punctual Lights**, **Custom Properties** and **Apply Modifiers** on and **Compression** off. Aim for under 5 MB and 150,000 triangles; 25 MB is the most that can be stored.

**Doorways:** drag the space against another room and press **Connect touching rooms**, or click a wall with the **Doorway tool**. The gallery cuts a hole through the Blender wall and builds a short passage. Doorways follow when you move a room, and turn red when there is no room behind them any more.

In the editor you can then change the size, turn the space, give its walls and floor another colour or pattern, add a wall text, change sound, lamps, brightness, background colour and labels, and add more works. **Replace the Blender file...** loads a newer version and keeps those changes.

## Things you can set by hand in exhibition.json

Rooms: `speakers` (a list like `[{"x":6,"z":-5,"music":["music/a.mp3"],"volume":1,"range":14}]`, an empty list means a silent room), `lighting` (`panels` or `spots`), `wall` and `floor` (a style name), `floorColor`, `wallImage`, `floorImage`, `wallScale`, `floorScale` (metres per tile), `text` (`{"title":"..","body":"..","wall":"left","at":0}`), `model` (a room made in Blender, for example `"models/room-hall.glb"`), `baked`, `light` (brightness, 1 is normal, 0 is dark), `lamps` (a list like `[{"x":0,"z":0,"y":3.8,"color":"#ff8800","power":1,"range":22}]`). `free`, `shift`, `start`, `openings`, `stretch`, `quarter` and `look` belong to a space from Blender and are set by the editor.

Exhibition: `cover` (the picture on the home screen, for example `"art/themonkbythesea.jpg"`, otherwise the first picture is used), `online` (`false` turns other visitors off), `trackers` (a list of tracker addresses, only for advanced use), `start` (the id of the first room), `wallSound` (0 to 1, default 0.5). Works: `plinth` (sculpture, in metres, none by default, so it stands on the floor), `turn` (degrees), `type` (`photo`, `video` or `sculpture`), `img` / `video` / `model`, `h` (height on the wall) or `size` (sculpture height), `sound` (video), `spin` (sculpture). Images, videos and 3D models only load on your GitHub Pages address, not when you double-click `gallery.html`.

## Tips

- Images: about 1600 pixels on the long side, JPG, under 1 MB. Video: MP4 (H.264), under about 20 MB. Music: MP3, a few MB.
- Only use music, images and models you made or have the licence to use on a public website.
- One rectangular room with a Blender model over it (`model` on a room, by hand): export a `.glb` (glTF Binary, no compression) and keep the walls and doorways where they are.
- For a whole space of any shape, use **Add a space from Blender...** in the editor (see below).
