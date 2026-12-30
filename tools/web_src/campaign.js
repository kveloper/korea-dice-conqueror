// Same campaign rules and computer scoring as campaign.gd.
const names = ['레드','그린','블루','옐로우','화이트','중립']
const colors = ['#ff686d','#53de98','#59acff','#ffd055','#e2e9f5','#54748b']
const groups = ['관북','관서','해서','관동','기호','호서','호남','영남','제주']
const [DEPLOY, ATTACK, MOVE, WON, PICK, NEUTRAL] = [0,1,2,3,4,5]
const goal = Math.ceil(tiles.length / 2)
const ids = tiles.map((_,i) => i)
const regions = Object.fromEntries(groups.map(g => [g,ids.filter(i => tiles[i].group === g)]))
const bonus = g => Math.max(2, Math.ceil(regions[g].length/5))
const clamp = (x,min,max) => Math.max(min, Math.min(x,max))
const rand = n => Math.floor(Math.random()*n)
const roll = n => Array.from({length:n}, () => 1+rand(6)).sort((a,b) => b-a)

class Campaign {
  // Keep the five color slots in saves: true = player, false = CPU, null = out.
  static canStart(human) { return human.filter(h => h !== null).length >= 2 }
  constructor(human, save) {
    if (!Campaign.canStart(human)) throw new RangeError('두 세력 이상이 참여해야 합니다.')
    this.save = save
    this.human = human.slice()
    this.owner = ids.map(() => NEUTRAL)
    this.army = ids.map(() => 0)
    this.bases = human.map(() => -1)
    this.round = 1
    this.log = []
    this.last = null
    this.phase = PICK
    this.nextPick()
  }
  static load(data,save) {
    if (!data || ![DEPLOY,ATTACK,MOVE,WON].includes(data.phase) ||
        data.owner?.length !== tiles.length || data.army?.length !== tiles.length ||
        data.human?.length !== 5 || data.bases?.length !== 5 ||
        !data.bases.every((i,p) => i === -1 || data.owner[i] === p) ||
        !data.owner.includes(data.player) || data.player === NEUTRAL) return null
    const game = Object.assign(Object.create(Campaign.prototype),data,{save})
    game.tally()
    if (game.hasWon()) game.phase = WON
    return game
  }
  place(p,i) {
    this.bases[p] = i
    this.owner[i] = p
    this.army[i] = 3
  }
  choose(i) {
    if (this.phase !== PICK || this.owner[i] !== NEUTRAL) return false
    this.place(this.player,i)
    this.nextPick()
    return true
  }
  nextPick() {
    this.player = this.human.findIndex((h,p) => h && this.bases[p] < 0)
    if (this.player >= 0) return this.tally()
    const free = ids.filter(i => this.owner[i] === NEUTRAL)
    this.human.forEach((h,p) => { if (h === false) this.place(p, free.splice(rand(free.length),1)[0]) })
    this.player = this.human.findIndex(h => h !== null)
    this.tally()
    this.begin()
  }
  isBase(i) { return i >= 0 && this.bases[this.owner[i]] === i }
  lastStanding() {
    return this.counts[this.player] > 0 && this.counts.every((n,p) => p === this.player || n === 0)
  }
  hasWon() {
    return this.phase !== PICK && (this.counts[this.player] >= goal || this.lastStanding())
  }
  tally() {
    this.counts = this.human.map(() => 0)
    for (const p of this.owner) if (p !== NEUTRAL) this.counts[p]++
    this.control = {}
    for (const g of groups) {
      const p = this.owner[regions[g][0]]
      this.control[g] = p !== NEUTRAL && regions[g].every(i => this.owner[i] === p) ? p : -1
    }
  }
  begin() {
    this.phase = DEPLOY
    this.attacks = 0
    this.pool = Math.max(3,Math.floor(this.counts[this.player]/3))
    for (const g of groups) if (this.control[g] === this.player) this.pool += bonus(g)
    this.save(this)
  }
  record(event) {
    this.log.unshift(event)
    if (this.log.length > 40) this.log.pop()
  }
  deploy(i,n) {
    if (this.phase !== DEPLOY || this.owner[i] !== this.player || !Number.isInteger(n) || n < 1 || n > this.pool) return false
    this.army[i] += n
    this.pool -= n
    if (!this.pool) this.phase = ATTACK
    this.save(this)
    return true
  }
  autoDeploy() {
    const front = ids.filter(i => this.owner[i] === this.player && this.border(i))
    for (let k = Math.min(3,front.length); k > 0; k--) {
      this.deploy(front.splice(rand(front.length),1)[0],Math.ceil(this.pool/k))
    }
  }
  legal(a,b) {
    return this.owner[a] === this.player && this.army[a] > 1 && tiles[a].near.includes(b) &&
      (this.phase === MOVE ? this.owner[b] === this.player : this.phase === ATTACK && this.owner[b] !== this.player)
  }
  fight(a,b,n) {
    if (this.phase !== ATTACK || !this.legal(a,b) || this.attacks >= 3 || !Number.isInteger(n) || n < 1 || n >= this.army[a]) return false
    const def = this.owner[b], base = this.isBase(b), initial = this.army[b], rolls = []
    this.army[a] -= n
    let left = n
    while (left && this.army[b]) {
      const red = roll(Math.min(left,3)), blue = roll(Math.min(this.army[b],2))
      for (let k=0;k<Math.min(red.length,blue.length);k++) {
        if (red[k] > blue[k]) this.army[b]--
        else left--
      }
      rolls.push([red,blue])
    }
    const win = left > 0, eliminated = base && win
    this.last = {a,b,p:this.player,def,rolls,lost:[n-left,initial-this.army[b]],win,eliminated}
    if (win) {
      this.army[b] = left
      this.owner[b] = this.player
      if (base) {
        this.bases[def] = -1
        for (const i of ids) if (this.owner[i] === def) {
          this.owner[i] = NEUTRAL
          this.army[i] = 0
        }
      }
      this.tally()
    }
    this.attacks++
    this.record(names[this.player]+' · '+tiles[b].name+(win?' 점령':' 공격 실패'))
    if (eliminated) this.record(names[def]+' 핵심 거점 함락 · 탈락')
    if (this.hasWon()) this.phase = WON
    else if (this.attacks === 3) this.phase = MOVE
    this.save(this)
    return true
  }
  advance() {
    if (this.phase === ATTACK) {
      this.phase = MOVE
      this.save(this)
    } else if (this.phase === MOVE) {
      do {
        this.player = (this.player+1)%5
        if (!this.player) this.round++
      } while (!this.counts[this.player])
      this.begin()
    }
  }
  move(a,b,n) {
    if (this.phase !== MOVE || !this.legal(a,b) || !Number.isInteger(n) || n < 1 || n >= this.army[a]) return false
    this.army[a] -= n
    this.army[b] += n
    this.record(names[this.player]+' · '+tiles[b].name+'에 '+n+'명 이동')
    this.advance()
    return true
  }
  border(i) { return tiles[i].near.some(j => this.owner[j] !== this.player) }
  attackSize(a,b) { return Math.max(0,this.army[a]-(this.isBase(a) && !this.isBase(b)?3:1)) }
  plan() {
    const {player,phase,army,owner,counts} = this
    let best = -Infinity, pair = [-1,-1]
    for (const a of ids) {
      if (owner[a] !== player || (phase !== DEPLOY && army[a] < 2)) continue
      if (phase === MOVE && (this.border(a) || (this.isBase(a) && army[a]<=3))) continue
      for (const b of tiles[a].near) {
        let score = Math.random()
        if (phase === MOVE) {
          if (owner[b] !== player || !this.border(b)) continue
          score += army[a]
        } else {
          if (owner[b] === player) continue
          const force = this.attackSize(a,b) + (phase === DEPLOY ? this.pool : 0)
          if (force<=0 || (phase === ATTACK && force<army[b] && army[b]>3)) continue
          score += owner[b] === NEUTRAL ? 2 : clamp((counts[player]-counts[owner[b]])*.42,-8,8)
          if (this.isBase(b)) score += 32
          if (this.isBase(a) && phase === DEPLOY) score += 4
          score += Math.min(force-army[b],10)*.45
          for (const j of tiles[b].near) score += owner[j] === player ? .6 : -.2
          if (force < army[b]*1.4) score -= 60
          if (this.control[tiles[b].group] !== -1) score += 2
        }
        if (score > best) { best = score; pair = [a,b] }
      }
    }
    return pair
  }
  step() {
    if (this.human[this.player] || this.phase === WON || this.phase === PICK) return
    const [a,b] = this.plan()
    if (this.phase === DEPLOY) this.deploy(a,this.pool)
    else if (a < 0) this.advance()
    else if (this.phase === ATTACK) this.fight(a,b,this.attackSize(a,b))
    else this.move(a,b,this.army[a]-(this.isBase(a)?3:1))
  }
}
