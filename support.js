// Can this browser run the 3D gallery? Used by index.html and lite.html.
// Written in old-style JavaScript on purpose, so very old browsers can run the check itself.
function canRun3D() {
  try {
    // The gallery's own code uses these. An old browser throws an error here instead of showing a stuck page.
    new Function('const {a} = {a: 1}, f = (...c) => [...c, `${a}`]; for (const [x, y] of [[1, 2]]) f(x, y);');
    if (!window.Promise || !window.fetch || !window.URLSearchParams || !window.PointerEvent || !Object.values || !Array.prototype.includes) return false;
    var c = document.createElement('canvas'), gl = c.getContext('webgl') || c.getContext('experimental-webgl');
    if (!gl) return false;
    var x = gl.getExtension('WEBGL_lose_context'); if (x) x.loseContext();
    return true;
  } catch (e) { return false; }
}
