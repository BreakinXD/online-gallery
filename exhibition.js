// Your exhibition. This is the only file you need to edit to change what hangs in the gallery.
//
// Each painting is one line inside the list below.
//   title, artist, year, medium, desc, price, contact : the text shown on the label
//   img : the image file, e.g. 'art/slow-tide.jpg'  (put the file in the art folder)
//         If you leave img out, or the file is not found, a colourful placeholder is shown.
//   h   : height on the wall in metres (about 1.5 is a normal painting). The width follows the image shape.
//   room: which room it hangs in (hall, west or east, see ROOMS below). Leave out for the main hall.
//   wall: back | front | left | right      at: position along that wall in metres (0 = middle)
//   type : leave it out for a painting. 'photo' = photograph with a white mat. 'video' = a screen (also needs video:'video/clip.mp4',
//          add sound:true if it has sound). 'sculpture' = an object on a plinth in the middle of a room.
//   sculpture only: model:'models/piece.glb' (a 3D model), x and z = metres from the room centre, size = height in metres, spin:true to turn slowly.
//          Without a model you get a test shape.
//
// Tip: resize images to about 1600 pixels on the long side (JPG, under 1 MB) so the page loads fast.
// Example with a real image: add  img:'art/slow-tide.jpg',  to a line.

// The exhibition. title, subtitle and intro appear on the entrance screen before visitors walk in
// (intro: one string per paragraph). path: the rooms in the order you suggest visiting them. A room can appear twice.
const EXHIBITION = {
  title: 'Bodies, Silence, Screens',
  subtitle: 'A first exhibition',
  intro: [
    'Three rooms, three ways of looking. The first room is about bodies, the second about silence and distance, the third about images made for screens.',
    'Walk at your own pace and click any work to read its label. The blue dotted line on the map shows a suggested path.'
  ],
  path: ['hall', 'west', 'hall', 'east']
};

// Rooms. x, z = centre of the room in metres, w = width, d = depth, color = wall colour.
// doors: a doorway in a wall (back, front, left or right) at position "at" along that wall (0 = middle).
// Rooms that touch share a wall, so give both rooms a door at the same spot.
// music: a playlist for that room, e.g. music:['music/a.mp3','music/b.mp3'] (files go in the music folder).
//        Leave it out to hear a soft generated test sound. music:false means no speaker in that room.
// speaker (optional): {x:6, z:-5} = metres from the room centre. range (optional): how far the sound carries, default 14.
// text (optional): {title:'..', body:'..'} is a wall text for the room. Add wall:'left' and at:0 to choose where it hangs (default: back wall, near the left corner).
const ROOMS = [
  {id:'hall', name:'Main hall', x:0,   z:0, w:20, d:14, color:0xeceef0, music:['music/chvenisxeulebi.mp3'], text:{title:'Bodies', body:'Three painters from three different periods look at the human body in their own way. Goya, Courbet and De Chirico hang side by side here. Behind you, a photograph brings the subject to the present day.', wall:'back', at:-8.6}, doors:[{wall:'left', at:0}, {wall:'right', at:0}]},
  {id:'west', name:'West room', x:-17, z:0, w:14, d:14, color:0x45474d, music:['music/sherman.mp3'], text:{title:'Silence', body:'Caspar David Friedrich often painted people standing at the edge of something huge, like the sea or the gate of a graveyard. Very little moves in these pictures. They ask you to stand still and look.', wall:'left', at:0}, doors:[{wall:'right', at:0}]},
  {id:'east', name:'East room', x:17,  z:0, w:14, d:14, color:0xcdd5cc, music:['music/weddingbells.mp3'], text:{title:'Screens', body:'The last room moves from paint to pixels. Digital images, a video and a 3D model share the space, and all of them were made to be seen on a screen.', wall:'right', at:-3.5}, doors:[{wall:'left', at:0}]}
];

const ART = [
  // Front wall of the main hall (behind you when you enter)
  {type:'photo', title:'The Cyclist', artist:'Your Name', year:2026, img:'art/iosebidze80.png', medium:'Photograph', desc:'A person stands with a bicycle in front of a worn wall in the city.', price:'Not for sale', contact:'you@example.com', h:1.6, room:'hall', wall:'front', at:0},
  // Back wall (in front of you when you enter)
  {title:'Two Seated Nudes', artist:'Giorgio de Chirico', year:'-', img:'art/1343111766_large-image_giorgiodechiricoreproductiontwoseatednude1926035large.jpg', medium:'Oil on canvas', desc:'Placeholder text. Replace it with your own description.', price:'Not for sale', contact:'-', h:1.8, wall:'back', at:-6},
  {title:'The Nude Maja', artist:'Francisco de Goya', year:'1797-1800', img:'art/Goya_Maja_naga2.jpg', medium:'Oil on canvas', desc:'One of Goya\'s best known paintings. It is now in the Prado Museum in Madrid.', price:'Not for sale', contact:'-', h:1.2, wall:'back', at:0},
  {title:'The Origin of the World', artist:'Gustave Courbet', year:1866, img:'art/Origin-of-the-World.jpg.jpg', medium:'Oil on canvas', desc:'Painted in 1866. It is now in the Musee d\'Orsay in Paris.', price:'Not for sale', contact:'-', h:1.4, wall:'back', at:6},

  // West room
  {title:'Cemetery Entrance', artist:'Caspar David Friedrich', year:1825, img:'art/friedrich_friedhof.jpg', medium:'Oil on canvas', desc:'Two tall gateposts frame the entrance to a cemetery.', price:'Not for sale', contact:'-', h:1.8, room:'west', wall:'back', at:-3},
  {title:'The Monk by the Sea', artist:'Caspar David Friedrich', year:'1808-1810', img:'art/themonkbythesea.jpg', medium:'Oil on canvas', desc:'A lone figure stands in front of an empty sea and a huge sky.', price:'Not for sale', contact:'-', h:1.4, room:'west', wall:'back', at:3},

  // East room
  {type:'video', title:'Graffiti Huevolution', artist:'Your Name', year:2026, video:'video/Graffiti%20Huevolution.mp4', medium:'Video', desc:'Placeholder text. Replace it with your own description.', price:'Not for sale', contact:'you@example.com', h:1.5, room:'east', wall:'right', at:0},
  {type:'sculpture', title:'Frank', artist:'misterdevious', year:'-', model:'models/frank.glb', medium:'3D model', desc:'3D model by misterdevious on Sketchfab, licence CC BY-NC-SA 4.0. Used here for testing only.', price:'Not for sale', contact:'-', room:'east', x:0, z:2, size:1.3, spin:true},
  {title:'Sulfur Surfer', artist:'Bladee', year:'-', img:'art/sulfursurfer.png', medium:'Digital artwork', desc:'Cover art, used here as a test image.', price:'Not for sale', contact:'you@example.com', h:1.6, room:'east', wall:'back', at:-3},
  {title:'Wedding Bells', artist:'Unknown', year:'-', img:'art/weddingbells.jpg', medium:'Digital artwork', desc:'Placeholder text. Replace it with your own description.', price:'Not for sale', contact:'you@example.com', h:1.6, room:'east', wall:'back', at:3},


  // Taken down for now. To hang one again, remove the // at the start of its line and add a comma at the end of the line before it.
  // {title:'The Starry Night', artist:'Vincent van Gogh', year:1889, img:'art/starrynight.jpg', medium:'Oil on canvas', desc:'Painted in 1889 from the view outside his window at an asylum in Saint-Remy, France.', price:'Not for sale', contact:'-', h:1.4, wall:'back', at:-6}
  // {title:'The Scream', artist:'Edvard Munch', year:1893, img:'art/thescream.jpg', medium:'Tempera and crayon on cardboard', desc:'Munch made several versions of this image. This is the best known one.', price:'Not for sale', contact:'-', h:1.8, wall:'back', at:0}
  // {title:'The Last Supper', artist:'Leonardo da Vinci', year:'1495-1498', img:'art/thelastsupper.jpg', medium:'Tempera and oil on plaster', desc:'A wall painting in the dining hall of Santa Maria delle Grazie in Milan.', price:'Not for sale', contact:'-', h:1.4, wall:'back', at:6}
  // {title:'Guernica', artist:'Pablo Picasso', year:1937, img:'art/PicassoGuernica.jpg', medium:'Oil on canvas', desc:'Picasso painted it in response to the bombing of the town of Guernica in the Spanish Civil War.', price:'Not for sale', contact:'-', h:1.4, room:'west', wall:'back', at:-3}
  // {title:'Warlord', artist:'Unknown', year:'-', img:'art/warlord.jpg', medium:'Digital artwork', desc:'Placeholder text. Replace it with your own description.', price:'Not for sale', contact:'you@example.com', h:1.5, room:'west', wall:'back', at:3}
  // {type:'sculpture', title:'Knot No. 1', artist:'Placeholder', year:2026, medium:'Painted steel (test shape)', desc:'A test sculpture. Replace it with your own 3D model.', price:'Not for sale', contact:'you@example.com', room:'hall', x:-6, z:2, size:1.0, spin:true}
];
