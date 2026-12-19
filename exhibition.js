// Your exhibition. This is the only file you need to edit to change what hangs in the gallery.
//
// Each painting is one line inside the list below.
//   title, artist, year, medium, desc, price, contact : the text shown on the label
//   img : the image file, e.g. 'art/slow-tide.jpg'  (put the file in the art folder)
//         If you leave img out, or the file is not found, a colourful placeholder is shown.
//   h   : height on the wall in metres (about 1.5 is a normal painting). The width follows the image shape.
//   wall: back | front | left | right      at: position along that wall in metres (0 = middle)
//
// Tip: resize images to about 1600 pixels on the long side (JPG, under 1 MB) so the page loads fast.
// Example with a real image: add  img:'art/slow-tide.jpg',  to a line.

const ART = [
  // Back wall (in front of you when you enter)
  {title:'The Starry Night', artist:'Vincent van Gogh', year:1889, img:'art/starrynight.jpg', medium:'Oil on canvas', desc:'Painted in 1889 from the view outside his window at an asylum in Saint-Remy, France.', price:'Not for sale', contact:'-', h:1.4, wall:'back', at:-6},
  {title:'The Scream', artist:'Edvard Munch', year:1893, img:'art/thescream.jpg', medium:'Tempera and crayon on cardboard', desc:'Munch made several versions of this image. This is the best known one.', price:'Not for sale', contact:'-', h:1.8, wall:'back', at:0},
  {title:'The Last Supper', artist:'Leonardo da Vinci', year:'1495-1498', img:'art/thelastsupper.jpg', medium:'Tempera and oil on plaster', desc:'A wall painting in the dining hall of Santa Maria delle Grazie in Milan.', price:'Not for sale', contact:'-', h:1.4, wall:'back', at:6},

  // Left wall
  {title:'Guernica', artist:'Pablo Picasso', year:1937, img:'art/PicassoGuernica.jpg', medium:'Oil on canvas', desc:'Picasso painted it in response to the bombing of the town of Guernica in the Spanish Civil War.', price:'Not for sale', contact:'-', h:1.4, wall:'left', at:-3},
  {title:'Warlord', artist:'Unknown', year:'-', img:'art/warlord.jpg', medium:'Digital artwork', desc:'Placeholder text. Replace it with your own description.', price:'Not for sale', contact:'you@example.com', h:1.5, wall:'left', at:3},

  // Right wall
  {title:'Sulfur Surfer', artist:'Bladee', year:'-', img:'art/sulfursurfer.png', medium:'Digital artwork', desc:'Cover art, used here as a test image.', price:'Not for sale', contact:'you@example.com', h:1.6, wall:'right', at:-3},
  {title:'Wedding Bells', artist:'Unknown', year:'-', img:'art/weddingbells.jpg', medium:'Digital artwork', desc:'Placeholder text. Replace it with your own description.', price:'Not for sale', contact:'you@example.com', h:1.6, wall:'right', at:3}
];
