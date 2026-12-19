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
  {title:'Sulfur Surfer', artist:'haxa', year:2026,img:'art/6c9809a2434352295647e59d14094232.1000x1000x1.png', medium:'Oil on canvas', desc:'Layers of blue and chalk white, built up over one winter.', price:'$3,700', contact:'mara@example.com', w:2.2, h:1.6, wall:'back', at:-6},
  {title:'Paper Moons', artist:'Ilia Beridze', year:2024, medium:'Acrylic on canvas', desc:'A circle for every night the painter stayed up late.', price:'$900', contact:'ilia@example.com', w:1.6, h:2.0, wall:'back', at:0},
  {title:'Field Notes No. 4', artist:'Nino Kapanadze', year:2026, medium:'Gouache on paper', desc:'Fast marks from a notebook, enlarged to wall size.', price:'$650', contact:'nino@example.com', w:2.2, h:1.6, wall:'back', at:6},
  {title:'Quiet Machine', artist:'Tomas Reyes', year:2023, medium:'Archival digital print', desc:'Soft geometric shapes that look like a machine at rest.', price:'$300', contact:'tomas@example.com', w:1.8, h:1.4, wall:'left', at:-3},
  {title:'Orange Hour', artist:'Lea Hartmann', year:2025, medium:'Oil on board', desc:'The last light of the day, reduced to a few strong shapes.', price:'$1,500', contact:'lea@example.com', w:1.8, h:1.4, wall:'left', at:3},
  {title:'Stripes for Tuesday', artist:'Sam Okoye', year:2024, medium:'Acrylic on canvas', desc:'Bands of colour that shift as you walk past.', price:'$800', contact:'sam@example.com', w:1.8, h:1.4, wall:'right', at:-3},
  {title:'Low Light', artist:'Ana Rossi', year:2026, medium:'Mixed media', desc:'Torn paper and paint, lit from below.', price:'$1,100', contact:'ana@example.com', w:1.8, h:1.4, wall:'right', at:3},
  {title:'Untitled (Window)', artist:'Davit Lomidze', year:2022, medium:'Oil on canvas', desc:'A window with nothing in it, which is the point.', price:'Not for sale', contact:'davit@example.com', w:2.4, h:1.6, wall:'front', at:0}
];
