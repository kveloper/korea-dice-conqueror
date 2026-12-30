// Run with Node.js. No installed packages needed.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const {tiles,sea,dokdo} = require('../board.json')
const atlas = require('../atlas.json')
const script = fs.readFileSync(__dirname+'/web_src/campaign.js','utf8')
let seed=902
const math=Object.create(Math)
math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296)
const {Campaign,goal,ATTACK,DEPLOY,MOVE,WON,PICK,NEUTRAL}=new Function('tiles','Math',
  script+'\nreturn {Campaign,goal,ATTACK,DEPLOY,MOVE,WON,PICK,NEUTRAL}')(tiles,math)
assert.equal(tiles.length,328)
assert.equal(goal,164)
assert.equal(sea.length,7)
assert.equal(dokdo.length,2)
let edges=0
tiles.forEach((t,i)=>{
  assert(atlas[t.name])
  for(const j of t.near) {
    assert(tiles[j].near.includes(i))
    edges++
  }
})
assert.equal(edges,1674)
let saved
const save=m=>saved=JSON.stringify(m)
const g=new Campaign([false,true,false,true,false],save)
const u=tiles.findIndex(t=>t.name==='울릉')
assert.equal(g.phase,PICK)
assert.equal(g.player,1)
assert(g.choose(u))
assert.equal(g.phase,PICK)
assert(!g.hasWon())
assert.equal(g.player,3)
assert(!g.choose(u))
assert(g.choose(0))
assert.equal(g.player,0)
assert.deepEqual(g.counts,[1,1,1,1,1])
assert.equal(g.phase,DEPLOY)
assert.equal(g.pool,3)
const a=tiles[u].near[0]
for(let i=1;i<120;i++) if(!g.isBase(i)) {
  g.owner[i]=1
  g.army[i]=3
}
g.owner[a]=0
g.army[a]=100
g.tally()
assert(g.counts[1]>100)
assert(!g.deploy(u,1))
assert(g.deploy(a,3))
assert(!g.fight(a,u,103))
assert(g.fight(a,u,99))
assert(g.last.eliminated)
assert.equal(g.bases[1],-1)
assert.equal(g.counts[1],0)
const restored=Campaign.load(JSON.parse(saved),save)
assert.deepEqual(restored.last,g.last)
assert.equal(restored.phase,ATTACK)
restored.advance()
assert.equal(restored.phase,MOVE)
assert(restored.move(u,a,1))
assert.equal(restored.player,2)

// Two survivors, with one extra territory that turns neutral on elimination.
const duel=new Campaign(Array(5).fill(true),save)
duel.place(2,a)
duel.place(4,u)
const extra=tiles[u].near[1]
duel.owner[extra]=4
duel.army[extra]=3
duel.player=2
duel.tally()
duel.begin()
assert(duel.deploy(a,duel.pool))
duel.army[a]=100
duel.attacks=2
assert(!duel.hasWon())
assert(duel.fight(a,u,99))
assert.equal(duel.phase,WON)
assert.deepEqual(duel.counts,[0,0,2,0,0])
assert.equal(duel.owner[extra],NEUTRAL)
assert.equal(duel.army[extra],0)
assert.equal(JSON.parse(saved).phase,WON)
duel.advance()
assert.equal(duel.player,2)
assert.equal(duel.phase,WON)
const old=JSON.parse(saved)
old.phase=MOVE
assert.equal(Campaign.load(old,save).phase,WON)

// The territory goal still wins while an opponent is alive.
const race=new Campaign(Array(5).fill(true),save)
race.place(0,a)
race.place(1,extra)
let remaining=goal-2
for(let i=0;remaining>0;i++) if(i!==u && race.owner[i]===NEUTRAL) {
  race.owner[i]=0
  race.army[i]=1
  remaining--
}
race.tally()
race.begin()
assert(!race.hasWon())
assert(race.deploy(a,race.pool))
assert(race.fight(a,u,1))
assert.equal(race.counts[0],goal)
assert.equal(race.phase,WON)
assert(!race.lastStanding())

for(let n=0;n<8;n++) {
  const game=new Campaign(Array(5).fill(false),()=>{})
  let steps=0
  while(game.phase!==WON && steps<10000) {
    game.step()
    steps++
    assert(game.attacks<=3)
    for (let p=0;p<5;p++) assert.equal(game.counts[p]===0,game.bases[p]===-1)
    for(let i=0;i<tiles.length;i++) assert.equal(game.owner[i]===NEUTRAL,game.army[i]===0)
  }
  assert.equal(game.phase,WON)
  assert(game.counts[game.player]===goal || game.counts.filter(n=>n>0).length===1)
  console.log('AI',n+1,'round',game.round,'actions',steps)
}
// Cover every combination of controllers without changing the seeded games above.
for (let code=0;code<3**5;code++) {
  const slots=Array.from({length:5},(_,p)=>[null,false,true][Math.floor(code/3**p)%3])
  const active=slots.flatMap((h,p)=>h===null?[]:[p])
  if (active.length<2) {
    assert.throws(()=>new Campaign(slots,save),RangeError)
    continue
  }
  const match=new Campaign(slots,save)
  for (const p of active.filter(p=>slots[p])) {
    assert.equal(match.player,p)
    assert(match.choose(p))
  }
  assert.deepEqual(match.counts,slots.map(h=>h===null?0:1))
  assert.equal(match.owner.filter(p=>p===NEUTRAL).length,328-active.length)
  const resumed=Campaign.load(JSON.parse(saved),save)
  assert.deepEqual(resumed.human,slots)
  for (const p of active) {
    assert.equal(resumed.player,p)
    assert.equal(resumed.round,1)
    assert(resumed.deploy(resumed.bases[p],resumed.pool))
    resumed.advance()
    resumed.advance()
  }
  assert.equal(resumed.round,2)
  assert.equal(resumed.player,active[0])
}
console.log('PASS: 243 team configurations')
