const island = tiles.findIndex(t => t.name === '울릉')
const route = ['부산','대구','대전','서울','평양','원산','함흥','청진'].map(name => tiles.findIndex(t => t.name === name))
const zones = ['#606588','#45718b','#796262','#51797b','#727665','#477e86','#706080','#516f97','#8b7267']
const gold = '#ffbe54', teal = '#52eed7', ink = '#041322'
function polygon(ring) {
  const path = new Path2D()
  for (const [x,y] of ring) path.lineTo(x,y)
  path.closePath()
  return path
}
const shapes = tiles.flatMap((t,i) => t.rings.map(ring => {
  const xs = ring.map(pt=>pt[0]), ys = ring.map(pt=>pt[1])
  const x = Math.min(...xs), y = Math.min(...ys), w = Math.max(...xs)-x, h = Math.max(...ys)-y
  return {i,path:polygon(ring),x,y,w,h,area:w*h}
})).sort((a,b)=>b.area-a.area)
const dokdoPaths = dokdo.map(polygon)
const ulleungPath = polygon(tiles[island].rings[0])
const mapCanvas = document.querySelector('#map'), ctx = mapCanvas.getContext('2d')
const pointers = new Map()
let width, height, ratio, zoom, minZoom, ox, oy, hover = -1, group = '', frame = 0
let origin, dragged, lastCenter, lastDistance
const pos = i => [tiles[i].pos[0]*zoom+ox,tiles[i].pos[1]*zoom+oy]
function confine() {
  ox = clamp(ox,width*.23-675*zoom,width*.77)
  oy = clamp(oy,height*.23-1100*zoom,height*.77)
}
function fit() {
  zoom = minZoom
  ox = width/2-335*zoom
  oy = height/2-550*zoom
  hover = -1
  redraw()
}
function centerOn(i) {
  zoom = Math.max(zoom,3.6)
  ox = width/2-tiles[i].pos[0]*zoom
  oy = height/2-tiles[i].pos[1]*zoom
  redraw()
}
function scaleAt(factor,x=width/2,y=height/2) {
  const old = zoom
  zoom = clamp(zoom*factor,minZoom,17)
  ox = x+(ox-x)*zoom/old
  oy = y+(oy-y)*zoom/old
  confine()
  redraw()
}
function resizeMap(reset=false) {
  const w = mapCanvas.clientWidth, h = mapCanvas.clientHeight
  if (!w || !h) return
  const fitBefore = !width || zoom === minZoom
  const dx = (w-width)/2, dy = (h-height)/2
  width = w
  height = h
  ratio = Math.min(devicePixelRatio||1,2.5)
  mapCanvas.width = Math.round(width*ratio)
  mapCanvas.height = Math.round(height*ratio)
  minZoom = Math.min((width-36)/675, Math.max(height-42,100)/1100)
  if (!game || reset || fitBefore || zoom<=minZoom) fit()
  else { ox+=dx; oy+=dy; confine(); redraw() }
}
new ResizeObserver(()=>resizeMap()).observe(mapCanvas)
function redraw() {
  if (!frame) frame = requestAnimationFrame(draw)
}
function outline(path,color,weight) {
  ctx.lineWidth = weight
  ctx.strokeStyle = color
  ctx.stroke(path)
}
function label(s,x,y,size,color='white',align='center') {
  ctx.font = size+'px Dice, sans-serif'
  ctx.fillStyle = color
  ctx.strokeStyle = ink
  ctx.lineWidth = 3.5
  ctx.textAlign = align
  ctx.textBaseline = 'middle'
  ctx.strokeText(s,x,y)
  ctx.fillText(s,x,y)
}
function circle(x,y,r,fill,edge,weight) {
  ctx.beginPath()
  ctx.arc(x,y,r,0,2*Math.PI)
  ctx.fillStyle = fill
  ctx.fill()
  if (edge) {
    ctx.strokeStyle = edge
    ctx.lineWidth = weight
    ctx.stroke()
  }
}
function draw() {
  frame = 0
  if (!width) return
  const intro = !game
  ctx.setTransform(ratio,0,0,ratio,0,0)
  ctx.clearRect(0,0,width,height)
  ctx.lineJoin = 'round'
  if (intro) {
    zoom = Math.min(height*.93/1100,width*.92/675)
    ox = width*.5-316*zoom
    oy = height*.5-550*zoom
    radar()
  }
  const visible = shapes.filter(s=>s.area*zoom*zoom>.65 && (s.x+s.w)*zoom+ox>=-4 && s.x*zoom+ox<width+4 &&
    (s.y+s.h)*zoom+oy>=-4 && s.y*zoom+oy<height+4)
  ctx.save()
  ctx.translate(ox,oy)
  ctx.scale(zoom,zoom)
  if (intro) for (const s of visible) if (s.area>35) outline(s.path,'#0afde226',7/zoom)
  for (const {i,path} of visible) {
    if (intro) ctx.fillStyle = 'hsl('+(178+8*Math.cos(i*12))+' 83% '+(19+16*Math.abs(Math.sin(i*17.27)))+'%)'
    else {
      const p = game.owner[i]
      ctx.fillStyle = p === NEUTRAL ? zones[groups.indexOf(tiles[i].group)] : colors[p]
    }
    ctx.fill(path)
    if (!intro && group && tiles[i].group!==group) { ctx.fillStyle='#031122bb'; ctx.fill(path) }
    if (!intro && (i===hover || i===selected)) { ctx.fillStyle='#ffffff55'; ctx.fill(path) }
    outline(path,intro?'#85f9e8ba':ink,(intro ? .8 : clamp(zoom*.54,.9,2.3))/zoom)
  }
  if (!intro) {
    for (const {i,path} of visible) if (game.legal(source,i)) outline(path,gold,2/zoom)
    for (const [id,c] of [[source,teal],[hover,'#fff'],[selected,'#fff']]) if (id>=0) {
      for (const s of visible) if (s.i===id) outline(s.path,c,(id===hover?1.6:3)/zoom)
    }
  }
  ctx.restore()
  ctx.setLineDash([5,5])
  ctx.beginPath()
  for (const [a,b] of sea) { ctx.moveTo(...pos(a)); ctx.lineTo(...pos(b)) }
  ctx.strokeStyle = '#90d6ec'
  ctx.lineWidth = 1.3
  ctx.stroke()
  ctx.setLineDash([])
  const islandColor = intro?teal:colors[game.owner[island]]
  function inset(paths,x,y,z,title) {
    const px = x*zoom+ox, py = y*zoom+oy
    ctx.save()
    ctx.translate(px,py)
    ctx.scale(z,z)
    ctx.translate(-x,-y)
    ctx.fillStyle = islandColor
    for (const path of paths) {
      ctx.fill(path)
      outline(path,!intro && selected===island?gold:'#b9f6ff',1.4/z)
    }
    ctx.restore()
    if (title) label(title,px,py+21,12,'#d5f1ff')
  }
  inset(dokdoPaths,673.27,633.18,Math.max(zoom,21),'독도')
  if (zoom<1.9) inset([ulleungPath],...tiles[island].pos,1.9,intro || !game.isBase(island)?'울릉':'')
  if (intro) return drawRoute()
  drawLabels()
}
function radar() {
  ctx.save()
  ctx.translate(width/2,height/2)
  const r = zoom*512
  ctx.lineWidth = 1
  ctx.strokeStyle='#28587799'
  for (const s of [.32,.57,.79,.98,1,1.2]) {
    ctx.beginPath()
    ctx.arc(0,0,r*s,0,Math.PI*2)
    ctx.stroke()
  }
  for (let k=0;k<180;k++) {
    ctx.rotate(Math.PI/90)
    ctx.beginPath()
    ctx.moveTo(r*.98,0)
    ctx.lineTo(k%15===0 ? 0 : r*(k%5?.969:.947),0)
    ctx.stroke()
  }
  ctx.restore()
}
function drawRoute() {
  const path = new Path2D()
  for (const i of route) path.lineTo(...pos(i))
  outline(path,ink,5)
  ctx.setLineDash([6,5])
  outline(path,gold,2.5)
  ctx.setLineDash([])
  for (const i of route) {
    const [x,y] = pos(i)
    circle(x,y,8,ink,gold,2)
    circle(x,y,4,'#fff1c7')
    label(tiles[i].name,x+14,y,clamp(zoom*19,12,17),'#fff','left')
  }
}
function drawLabels() {
  const fs = clamp(10+zoom*2,12,21)
  const nameSize = clamp(zoom*2.4,12,17)
  const marked = [], labels = []
  function reserve(x,y,w,h,force) {
    if (!force && marked.some(([a,b,r,s])=>Math.abs(a-x)<r+w && Math.abs(b-y)<s+h)) return false
    marked.push([x,y,w,h])
    return true
  }
  // Prioritize flags and troop strengths over labels in dense metropolitan areas.
  const priority = new Set([...game.bases,selected,source,...ids])
  for (const i of priority) {
    if (i<0) continue
    const [x,y] = pos(i)
    if (x < -60 || x>width+60 || y< -50 || y>height+50) continue
    const base = game.isBase(i)
    const display = prefs.labels && zoom>=3.2 && (zoom>=6 || tiles[i].name.length<4)
    if (game.owner[i]===NEUTRAL && !display && i!==selected) continue
    if (game.army[i] && !reserve(x,y,fs*(base ? .85 : .47*String(game.army[i]).length),fs*.64,base || i===selected || i===source)) continue
    if (base) {
      circle(x,y,fs*.86,ink,gold,2)
      const fx = x+fs*.55, fy = y-fs*.55
      const flag = new Path2D()
      flag.moveTo(fx,fy)
      flag.lineTo(fx,fy-19)
      flag.lineTo(fx+16,fy-13)
      flag.lineTo(fx,fy-7)
      ctx.fillStyle = colors[game.owner[i]]
      ctx.fill(flag)
      outline(flag,gold,1.6)
      reserve(fx+7,fy-11,9,8,true)
      labels.push([i,x,y+fs+10,14])
    } else if (display || i===selected) labels.push([i,x,game.army[i]?y-fs*1.35:y,nameSize])
    if (game.army[i]) label(game.army[i],x,y+1,fs)
  }
  for (const [i,x,y,size] of labels) {
    const name=tiles[i].name
    if (reserve(x,y,name.length*size*.52+2,size*.64,i===selected)) label(name,x,y,size)
  }
}
function locate(x,y) {
  const a = (x-ox)/zoom, b = (y-oy)/zoom
  const [u,v] = tiles[island].pos
  ctx.save()
  ctx.resetTransform()
  let id = -1
  if (zoom<1.9 && ctx.isPointInPath(ulleungPath,u+(a-u)*zoom/1.9,v+(b-v)*zoom/1.9)) id = island
  const factor = zoom/Math.max(zoom,21)
  if (dokdoPaths.some(path=>ctx.isPointInPath(path,673.27+(a-673.27)*factor,633.18+(b-633.18)*factor))) id = island
  for (let k=shapes.length-1;id<0 && k>=0;k--) {
    const s = shapes[k]
    if (a>=s.x && b>=s.y && a<=s.x+s.w && b<=s.y+s.h && ctx.isPointInPath(s.path,a,b)) id=s.i
  }
  ctx.restore()
  return id
}
function point(e) {
  const rect = mapCanvas.getBoundingClientRect()
  return [e.clientX-rect.left,e.clientY-rect.top]
}
const distance = (a,b) => Math.hypot(a[0]-b[0],a[1]-b[1])
function gesture() {
  const [a,b=a] = pointers.values()
  lastCenter = [(a[0]+b[0])/2,(a[1]+b[1])/2]
  lastDistance = distance(a,b)
}
mapCanvas.onwheel = e => {
  if (!game) return
  e.preventDefault()
  scaleAt(Math.exp(-clamp(e.deltaY*(e.deltaMode?16:1),-120,120)*.0025),...point(e))
}
const tip = document.querySelector('#tip')
function clearHover() {
  tip.hidden = true
  hover = -1
  redraw()
}
mapCanvas.onpointerleave = clearHover
mapCanvas.onpointerdown = e => {
  if (!game) return
  clearHover()
  mapCanvas.setPointerCapture(e.pointerId)
  pointers.set(e.pointerId,point(e))
  origin = point(e)
  dragged = pointers.size>1 || e.button!==0
  gesture()
}
mapCanvas.onpointermove = e => {
  if (!game) return
  const [x,y] = point(e)
  if (!pointers.has(e.pointerId)) {
    if (e.pointerType!=='mouse' || pointers.size) return
    const i = locate(x,y)
    if (i!==hover) { hover=i; redraw() }
    tip.hidden = i<0
    if (i>=0) {
      tip.textContent = tiles[i].name+' · '+names[game.owner[i]]+' '+game.army[i]+'명'
      tip.style.left = Math.min(width-tip.offsetWidth-4,x+14)+'px'
      tip.style.top = Math.max(4,y-43)+'px'
    }
    return
  }
  pointers.set(e.pointerId,[x,y])
  if (!dragged && distance(origin,[x,y])<6) return
  dragged = true
  const prev = lastCenter, dist = lastDistance
  gesture()
  ox += lastCenter[0]-prev[0]
  oy += lastCenter[1]-prev[1]
  scaleAt(dist && lastDistance ? lastDistance/dist : 1,...lastCenter)
}
mapCanvas.onpointerup = mapCanvas.onpointercancel = mapCanvas.onlostpointercapture = e => {
  if (!pointers.delete(e.pointerId)) return
  if (pointers.size) gesture()
  else if (!dragged && e.type==='pointerup' && distance(origin,point(e))<6) {
    const i = locate(...point(e))
    if (i>=0) selectTile(i)
  }
}
mapCanvas.oncontextmenu = e => e.preventDefault()
document.fonts.ready.then(redraw)
