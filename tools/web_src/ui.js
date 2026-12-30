const $ = sel => document.querySelector(sel)
const app = $('#app'), dialog = $('dialog'), popup = $('#popup')
const SAVE = 'korea-dice.campaign.1', PREF = 'korea-dice.settings.1'
const read = key => { try { return JSON.parse(localStorage.getItem(key)) } catch { return null } }
function write(key,data) {
  try { localStorage.setItem(key,JSON.stringify(data)); return true } catch { return false }
}
const prefs = {speed:1, volume:65, labels:true, ...read(PREF)}
let choices = [true,false,false,false,false], amount = 1, paused = false, saved = true
let aiTimer, resultTimer, chimeTimer
const save = m => { saved = write(SAVE,m) }
const audio = Object.fromEntries(Object.entries(sounds).map(([key,src])=>[key,new Audio(src)]))
function sound(key='click') {
  if (!prefs.volume) return
  const el = audio[key]
  el.volume = prefs.volume/100 * (key==='click' ? .32 : .54)
  el.currentTime = 0
  el.play().catch(()=>{})
}
const icons = {
  new:'M6 4L19 12L6 20Z',
  resume:'M4 10a8 8 0 1 0 3-5L4 8M4 3v5h5M12 8v5l3 1',
  settings:'M9 4l1-2h4l1 2 2 1 3-.1 2 3.6-2 2v3l2 2-2 3.6-3-.1-2 1-1 2h-4l-1-2-2-1-3 .1-2-3.6 2-2v-3l-2-2 2-3.6 3 .1Z M15.5 12a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0',
  credits:'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0M12 11v6M12 7v.5',
  rules:'M12 6Q8 3 2 5v14q6-2 10 1 4-3 10-1V5q-6-2-10 1v14',
  arrow:'M9 6l6 6-6 6',
  close:'M5 5l14 14M5 19L19 5',
  search:'M17 10A7 7 0 1 1 3 10a7 7 0 0 1 14 0M15 15l6 6',
  status:'M4 19v-6M11 19V5M18 19V9',
  history:'M5 3h14v18H5zM9 8h6M9 12h6M9 16h3',
  menu:'M3 6h18M3 12h18M3 18h18',
  flag:'M5 22V3l15 5-15 5'
}
const icon = key => `<svg aria-hidden="true" viewBox="0 0 24 24"><path d="${icons[key]}" fill="${key==='new'?'currentColor':'none'}" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`
const btn = (action,text,cls='',disabled=false) => `<button data-do="${action}" class="${cls}" ${disabled?'disabled':''}>${text}</button>`
const iconBtn = (key,label,cls='') => `<button class="${cls}" data-do="${key}" aria-label="${label}" title="${label}">${icon(key)}</button>`
const inked = (p,s) => `<span style="color:${p===NEUTRAL?'#afc7d9':colors[p]||'inherit'}">${s}</span>`
const dot = p => `<i style="background:${colors[p]}"></i>`
const titleRow = (title,right='') => `<div class="row"><h3>${title}</h3>${right}</div>`
function home() {
  close()
  clearTimeout(aiTimer)
  clearTimeout(chimeTimer)
  game = null
  selected = source = -1
  group = ''
  pointers.clear()
  clearHover()
  $('#result').hidden = true
  app.className = 'home'
  $('#start').innerHTML = [['new','게임 시작'],['resume','이어하기'],['rules','게임 방법'],['settings','설정'],['credits','제작자 정보']]
    .map(([key,text])=>btn(key,icon(key)+text+icon('arrow'),key==='new'?'primary':'',key==='resume' && !Campaign.load(read(SAVE),save))).join('')
  resizeMap(true)
}
function show(heading,html,cls='') {
  clearTimeout(aiTimer)
  dialog.className = cls
  popup.innerHTML = `<div class="row modalHead"><h2 id="heading">${heading}</h2>${iconBtn('close','닫기')}</div><div class="body">${html}</div>`
  if (!dialog.open) dialog.showModal()
  dialog.scrollTop=0
  if (cls==='search') $('#query').focus()
}
function close() {
  dialog.close()
  schedule()
}
function setup() {
  const human = choices.includes(true)
  const ready = Campaign.canStart(choices)
  let note = human?'164개 시군을 차지하거나 마지막까지 살아남으면 승리합니다.':'컴퓨터 세력의 전투를 관전합니다.'
  if (read(SAVE)) note = '새 게임이 시작되면 기존 자동 저장을 교체합니다.'
  if (!ready) note = '두 세력 이상이 참여해야 시작할 수 있습니다.'
  show('세력 설정',`<p>각 세력의 참여 방식을 선택하세요.</p>`+choices.map((h,p)=>
    `<div class="choice"><span>${dot(p)}${names[p]}</span>
      ${btn('human:'+p,'플레이어',h===true?'primary':'')}
      ${btn('cpu:'+p,'컴퓨터',h===false?'primary':'')}
      ${btn('off:'+p,'미참여',h===null?'primary':'')}</div>`).join('')
    +`<p class="gold">${note}</p>`+btn('play',human?'핵심 거점 선택':'관전 시작','wide primary',!ready))
}
function rules() {
  const parts = [
    ['승리 조건','164개 시군을 차지하거나 다른 세력이 모두 탈락해 혼자 남으면 즉시 승리합니다.'],
    ['핵심 거점','각 세력은 시작 지역에 3명을 둡니다. 깃발이 있는 거점을 잃으면 즉시 탈락하고 남은 영토가 중립으로 돌아갑니다.'],
    ['01　증원','통치하는 시군 수를 3으로 나눈 몫만큼 받습니다. 최소 3명이며 완전히 통치한 지방마다 보너스가 있습니다. 내 지역에 전부 배치하세요.'],
    ['02　공격','내 지역을 고른 뒤 인접한 적이나 중립 지역을 선택하세요. 1명은 남겨야 합니다. 턴당 최대 3회이며 병력이 없는 중립지 점령도 1회입니다.'],
    ['주사위 전투','공격은 최대 3개, 방어는 최대 2개를 굴립니다. 큰 눈부터 짝지어 비교하고 낮은 쪽이 1명씩 잃습니다. 동점은 방어 승리입니다. 한쪽이 전멸할 때까지 반복하며 공격 생존자는 점령지에 남습니다.'],
    ['03　이동','인접한 내 지역에 한 번 이동하거나 턴을 마치세요. 출발지에는 1명 이상 남겨야 합니다.'],
    ['지도 조작','한 손가락이나 마우스로 드래그해 이동하고 두 손가락이나 휠로 확대하세요. 점선은 해상 연결입니다. 현황에서 지방을 누르면 해당 지역을 강조합니다. 시군 이름 또는 인접 목록으로도 선택할 수 있습니다.'],
    ['자동 저장','거점 선택이 모두 끝난 뒤부터 행동마다 이 브라우저에 저장합니다.']]
  show('게임 방법',parts.map(([title,desc])=>`<h3 class="cyan">${title}</h3><p>${desc}</p>`).join(''))
}
function settings() {
  const full = document.fullscreenElement
  show('설정',`<label class="row" for="volume">효과음 <span class="cyan" id="percent">${prefs.volume}%</span></label><input type="range" id="volume" value="${prefs.volume}" min="0" max="100">
  <p>컴퓨터 속도</p><div class="flex">${['보통','빠르게','즉시'].map((t,i)=>btn('speed:'+i,t,prefs.speed===i?'primary':'')).join('')}</div>
  <p>확대 시 지명</p><div class="flex">${[true,false].map(v=>btn('labels:'+Number(v),v?'표시':'숨김',prefs.labels===v?'primary':'')).join('')}</div>
  ${document.fullscreenEnabled ? '<br>'+btn('screen',full?'전체 화면 해제':'전체 화면','wide'):''}`)
  $('#volume').oninput = e => {
    prefs.volume = Number(e.target.value)
    $('#percent').textContent = prefs.volume+'%'
    write(PREF,prefs)
  }
  $('#volume').onchange = ()=>sound()
}
function menu() {
  show('게임 메뉴',btn('close','계속하기','wide primary')+btn('rules','게임 방법','wide')+btn('settings','설정','wide')+btn('home','타이틀로 돌아가기','wide')+
    `<p>${game.phase===PICK?'거점 선택 중에는 저장되지 않습니다.':saved?'마지막 행동까지 자동 저장되었습니다.':'저장 실패 · 브라우저 저장 설정을 확인하세요.'}</p>`)
}
function status() {
  const rows = game.human.map((h,p)=>{
    if (h === null) return ''
    const i=game.bases[p], n=game.counts[p]
    const base = i>=0 ? btn('jump:'+i,tiles[i].name,'small') : (game.phase===PICK?h?'선택 대기':'무작위':'탈락')
    return `<div class="team ${game.player===p?'current':''}"><span>${dot(p)}${inked(p,names[p])}</span><span>${base}</span><b>${n}</b>
      <div class="track"><div style="background:${colors[p]};width:${n/goal*100}%"></div></div></div>`
  }).join('')
  const zones = groups.map(g=>{
    const n=regions[g].filter(i=>game.owner[i]===game.player).length
    return btn('zone:'+g,`<span>${inked(game.control[g],g)}</span><span class="gold">+${bonus(g)}</span><span>${n} / ${regions[g].length}</span>`,'zone '+(group===g?'active':''))
  }).join('')
  return `<section>${titleRow('세력 현황','<span class="cyan">'+goal+'칸 또는 단독 생존</span>')}${rows}</section>
    <section>${titleRow('지방 보너스')}<div class="row muted"><span>추가 병력</span>내 점령 / 전체</div>${zones}</section>`
}
function cityInfo() {
  if (selected<0) return '<h3>지역 정보</h3><p class="cyan">지도에서 시군을 선택하세요.</p><p>통치 세력과 병력, 지방 분류를 확인하고 지역의 역사와 지리를 알아보세요.</p>'
  const t=tiles[selected], p=game.owner[selected]
  return titleRow(t.name+(game.isBase(selected)?' '+icon('flag'):''),`<span class="cyan">${t.group} 지방</span>`)+
    `<div class="row">${inked(p,'통치　'+names[p])}<span>주둔　${game.army[selected]}명</span></div>
    <div class="row line"><span class="gold">역사와 지리</span>${btn('near','인접 '+t.near.length+'곳','small')}</div><p class="fact">${facts[t.name]}</p>`
}
function entries(list) {
  return list.map(i=>btn('jump:'+i,`<span>${tiles[i].name} · ${tiles[i].group}</span>${inked(game.owner[i],names[game.owner[i]]+' '+game.army[i]+'명')}`,'entry')).join('') || '<p>일치하는 시군이 없습니다.</p>'
}
function search() {
  show('시군 검색','<form><input type="search" enterkeyhint="search" autocomplete="off" id="query" placeholder="시군 이름 검색" aria-label="시군 이름 검색"><button class="primary">검색</button></form><div id="matches"></div>','search')
  const input=$('#query')
  let list
  input.oninput = ()=>{
    const q=input.value.trim()
    list = ids.filter(i=>tiles[i].name.includes(q) || (q==='독도' && i===island))
    $('#matches').innerHTML = q?entries(list):'<p>지명을 입력하거나 아래 지방을 선택하세요.</p><div class="regions">'+groups.map(g=>btn('list:'+g,g)).join('')+'</div>'
  }
  input.oninput()
  $('form').onsubmit = e=>{
    e.preventDefault()
    if (list.length===1) selectTile(list[0],true)
    else input.blur()
  }
}
const summary = r => names[r.p]+' · '+tiles[r.b].name+(r.win?' 점령':' 공격 실패')
function dice(r,roll) {
  const patterns=['','5','19','159','1379','13579','134679']
  const face=n=>`<b aria-label="${n}">${[...patterns[n]].map(x=>`<i style="grid-area:${Math.ceil(x/3)}/${(x-1)%3+1}"></i>`).join('')}</b>`
  return roll.map((side,k)=>`<div class="dice" style="--team:${colors[k?r.def:r.p]}">${k?'방어':'공격'}${side.map(face).join('')}<span>−${r.lost[k]}명</span></div>`).join('')
}
function historyPanel() {
  const r=game.last
  return titleRow('전투 기록',btn('history','상세 보기','small',!r))+(!r?'<p>아직 진행한 전투가 없습니다.</p>':
    inked(r.p,summary(r))+(r.rolls.length?dice(r,r.rolls[r.rolls.length-1]):'<p>중립지 무혈 점령 · 공격 1회</p>'))
}
function history() {
  const r=game.last
  show('최근 전투',(r?`<h3 class="gold">${tiles[r.a].name} → ${tiles[r.b].name} · ${r.win?'점령 성공':'방어 성공'}</h3><p>${inked(r.p,'공격 '+names[r.p]+' −'+r.lost[0]+'명')}　${inked(r.def,'방어 '+names[r.def]+' −'+r.lost[1]+'명')}</p>
  ${r.rolls.map(([a,b],i)=>`<div class="rolls"><span>${i+1}회</span><span>${a.join('　')}</span><span>${b.join('　')}</span></div>`).join('')||'<p>주둔 병력이 없어 전투 없이 점령했습니다.</p>'}`:'<p>아직 진행한 전투가 없습니다.</p>')+
  '<h3 class="cyan">최근 행동</h3>'+game.log.map(t=>'<p>'+t+'</p>').join(''))
}
function actions() {
  const {player:p,phase,pool,army,owner,human,attacks}=game
  if (phase===PICK) {
    const ready=owner[selected]===NEUTRAL
    return titleRow(inked(p,names[p]+' 핵심 거점'),'<span class="gold">초기 병력 3명</span>')+
      `<div class="prompt">${selected<0?'지도에서 한 곳을 선택하거나 검색하세요.':ready?tiles[selected].name+' · 인접 지역 '+tiles[selected].near.length+'곳':'다른 세력이 먼저 선택한 지역입니다.'}</div>`+
      btn('confirm','핵심 거점 확정','primary wide',!ready)
  }
  if (phase===WON) return titleRow(names[p]+' 승리')+btn('home','타이틀로','primary wide')
  const title = titleRow(['병력 증원','주사위 공격','병력 이동'][phase],'<span class="gold">'+['남은 '+pool+'명',attacks+' / 3회','선택 1회'][phase]+'</span>')
  if (!human[p]) return title+'<div class="prompt">'+(paused?'진행을 멈췄습니다.':'컴퓨터가 작전 중입니다.')+'</div>'+btn('pause',paused?'계속 진행':'일시 정지','primary wide')
  const deploy = phase===DEPLOY
  const valid = deploy ? owner[selected]===p : game.legal(source,selected)
  const limit = deploy ? pool : army[source]-1
  let prompt = deploy?'내 시군을 선택하세요.':source<0?'병력이 2명 이상인 내 시군을 선택하세요.':
    tiles[source].name+'에서 인접한 '+(phase===ATTACK?'적 또는 중립':'아군')+' 지역을 선택하세요.'
  let controls = ''
  if (valid) {
    prompt = deploy?tiles[selected].name+'에 증원':tiles[source].name+' → '+tiles[selected].name
    amount=clamp(amount,1,limit)
    controls = `<div class="amount">${btn('minus','−','',amount<=1)}<span>${amount}명</span>${btn('plus','+','',amount>=limit)}${btn('half','절반')}${btn('max','최대')}</div>`
  } else if (source>=0) controls=btn('clear','출발지 선택 해제','wide small')
  const action=['증원 배치',owner[selected]===NEUTRAL?'중립지 점령':'공격 실행','이동 후 턴 종료'][phase]
  return title+'<div class="prompt">'+prompt+'</div>'+controls+'<div class="commands">'+btn('commit',action,'primary',!valid)+
    (deploy?btn('auto','전선에 자동 배치'):btn('next',phase===ATTACK?'공격 종료 → 이동':'이동 없이 턴 종료'))+'</div>'
}
// Preserve unchanged buttons, including an in-progress tap during a fast AI turn.
function syncPanel(root,html) {
  const template=document.createElement('template')
  template.innerHTML=html
  function sync(parent,next) {
    const wanted=Array.from(next.childNodes)
    wanted.forEach((node,index)=>{
      const old=parent.childNodes[index]
      if (!old) parent.append(node)
      else if (old.isEqualNode(node)) return
      else if (old.nodeType===1 && old.cloneNode(false).isEqualNode(node.cloneNode(false))) sync(old,node)
      else old.replaceWith(node)
    })
    while (parent.childNodes.length>wanted.length) parent.lastChild.remove()
  }
  sync(root,template.content)
}
function render() {
  const {player:p,phase,human}=game
  const pick=phase===PICK
  $('#tools [data-do="base"]').hidden=pick
  const round = pick?'거점 선택':'라운드 '+String(game.round).padStart(2,'0')
  const turn = pick?(game.bases.filter(i=>i>=0).length+1)+' / '+human.filter(Boolean).length:human[p]?'플레이어':'컴퓨터'
  const stages = pick?'시작할 시군을 선택하세요':phase===WON?'게임 종료':['증원','공격','이동'].map((s,k)=>`<span class="${phase===k?'stage':''}">0${k+1}　${s}</span>`).join('')
  syncPanel($('header'),`<div class="round">${dot(p)}${round}</div>${inked(p,names[p]+' · '+turn)}<div class="stages">${stages}</div><span class="saved">${pick?'':saved?'자동 저장됨':'저장 실패'}</span>${btn('rules','게임 방법','desktop')}${btn('settings','설정','desktop')}${iconBtn('status','세력 현황','compact')}${iconBtn('history','전투 기록','compact')}${iconBtn('menu','게임 메뉴')}`)
  syncPanel($('aside'),status())
  const info=selected<0?'지역 미선택':tiles[selected].name+' · '+inked(game.owner[selected],names[game.owner[selected]]+' '+game.army[selected]+'명')
  const brief=`<div class="brief compact">${btn('info',info+(selected<0?'':'  ⓘ'),'',selected<0)}${btn('near','인접'+(selected<0?'':' '+tiles[selected].near.length+'곳'),'',selected<0)}</div>`
  const note = pick?'<h3 class="gold">거점을 지키세요</h3><p>깃발이 있는 거점을 빼앗기면 영토 수와 관계없이 탈락합니다. 모든 플레이어가 선택한 뒤 컴퓨터가 무작위로 시작합니다.</p>':historyPanel()
  syncPanel($('#dock'),brief+'<section class="desktop">'+cityInfo()+'</section><section class="actions">'+actions()+'</section><section class="desktop">'+note+'</section>')
  redraw()
  schedule()
}
function play(m) {
  if (!m) return show('이어하기','저장한 게임을 불러올 수 없습니다.')
  close()
  game=m
  paused=false
  selected=source=-1
  group=''
  amount=m.pool||1
  app.className='game'
  $('#tools').innerHTML = btn('search',icon('search')+'시군 검색')+btn('base',icon('flag')+'내 거점')
  render()
  resizeMap(true)
  if (m.phase===WON) winner()
}
function selectTile(i,jump=false) {
  if (jump) { close(); centerOn(i) }
  else sound()
  selected = i
  if (game.human[game.player]) {
    if (game.phase===DEPLOY) amount=game.pool
    else if (game.phase===ATTACK || game.phase===MOVE) {
      if (!game.legal(source,i)) source=game.owner[i]===game.player && game.army[i]>1?i:-1
      amount=source<0?1:game.army[source]-1
    }
  }
  render()
}
function winner() {
  const reason = game.lastStanding() ? '다른 모든 세력이 탈락했습니다.' : '영토 목표를 달성했습니다.'
  show('게임 종료',`<h2 class="cyan">${names[game.player]} 승리</h2><p>${reason}</p><p>${game.round}라운드 · ${game.counts[game.player]}개 시군 통치</p><div class="flex">${btn('close','지도 보기')}${btn('home','타이틀로','primary')}</div>`)
}
function battleResult() {
  const r=game.last
  if (game.human[r.p] || prefs.speed!==2) {
    if (r.rolls.length) sound('roll')
    if (r.win) {
      clearTimeout(chimeTimer)
      chimeTimer=setTimeout(()=>sound('capture'),r.rolls.length?460:0)
    }
  }
  if (game.human[r.p]) {
    const box=$('#result')
    box.innerHTML=summary(r)+(r.rolls.length?dice(r,r.rolls[r.rolls.length-1]):' · 공격 1회')
    box.hidden=false
    clearTimeout(resultTimer)
    resultTimer=setTimeout(()=>box.hidden=true,r.rolls.length?2100:1100)
  }
  if (game.phase===WON) winner()
  else if (r.eliminated && (game.human[r.def] || game.human[r.p])) {
    show('핵심 거점 함락',`<h2>${inked(r.def,names[r.def]+' 탈락')}</h2><p>${names[r.p]} 세력이 ${tiles[r.b].name} 거점을 점령했습니다. 탈락한 세력의 나머지 영토는 중립이 되었습니다.</p><div class="flex">${btn('close','계속 진행','primary')}${btn('home','타이틀로')}</div>`)
  }
}
function resetSelection() { selected=source=-1; amount=1 }
function turnChanged() {
  resetSelection()
  group=''
  if (game.human[game.player]) sound('capture')
}
function commit() {
  if (game.phase===DEPLOY && game.deploy(selected,amount)) {
    amount=game.pool
    if (!amount) source=selected
  } else if (game.phase===ATTACK && game.fight(source,selected,amount)) {
    source=game.last.win && game.army[selected]>1?selected:-1
    battleResult()
  } else if (game.phase===MOVE && game.move(source,selected,amount)) turnChanged()
}
function schedule() {
  clearTimeout(aiTimer)
  if (!game || game.human[game.player] || game.phase===WON || dialog.open || paused || document.hidden) return
  aiTimer=setTimeout(()=>{
    if (pointers.size || app.querySelector('button:active')) return schedule()
    const prev=game.phase, last=game.last
    game.step()
    if (prev===MOVE) turnChanged()
    if (last!==game.last) battleResult()
    render()
  },[1150,420,85][prefs.speed])
}
document.addEventListener('visibilitychange',schedule)
dialog.oncancel=e=>{e.preventDefault(); close()}
dialog.onclick=e=>{if(e.target===dialog) close()}
document.addEventListener('keydown',e=>{
  if (e.key==='Escape' && !dialog.open && game) { e.preventDefault(); menu() }
})
document.addEventListener('click',e=>{
  const button=e.target.closest('button[data-do]')
  if (!button || button.disabled) return
  const [key,arg]=button.dataset.do.split(':'), n=Number(arg)
  sound()
  switch(key) {
    case 'new': return setup()
    case 'human': case 'cpu': case 'off':
      choices[n]=key==='off'?null:key==='human'
      return setup()
    case 'play': return play(new Campaign(choices,save))
    case 'resume': return play(Campaign.load(read(SAVE),save))
    case 'home': return home()
    case 'settings': return settings()
    case 'speed': case 'labels':
      prefs[key]=key==='speed'?n:Boolean(n)
      write(PREF,prefs)
      redraw()
      return settings()
    case 'screen':
      close()
      return (document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen()).catch(()=>show('전체 화면','이 브라우저에서는 전체 화면을 사용할 수 없습니다.'))
    case 'credits': return show('제작자 정보','<h3 class="cyan">한반도 주사위 땅따먹기</h3><p>2026년 정상혁 제작</p><p>한국지리 · 역사 학습 전략 게임</p>')
    case 'rules': return rules()
    case 'menu': return menu()
    case 'close': return close()
    case 'search': return search()
    case 'list': return show(arg+' 지방',entries(regions[arg]))
    case 'near': return show(tiles[selected].name+' 인접 지역',entries(tiles[selected].near))
    case 'info': return show('지역 정보',cityInfo())
    case 'history': return history()
    case 'status': return show('현황',status(),'status')
    case 'zone': group=group===arg?'':arg; close(); fit(); break
    case 'jump': return selectTile(n,true)
    case 'base': return selectTile(game.bases[game.player],true)
    case 'in': return scaleAt(1.5)
    case 'out': return scaleAt(1/1.5)
    case 'fit': group=''; fit(); break
    case 'pause': paused=!paused; break
    case 'clear': resetSelection(); break
    case 'confirm':
      if (!game.choose(selected)) return
      sound('capture')
      resetSelection()
      group=''
      fit()
      if (game.phase!==PICK && game.human[game.player]) {
        selected=game.bases[game.player]
        amount=game.pool
      }
      break
    case 'commit': commit(); break
    case 'next':
      if (game.phase===MOVE) { game.advance(); turnChanged() }
      else { game.advance(); resetSelection() }
      break
    case 'auto': game.autoDeploy(); resetSelection(); break
    case 'minus': amount--; break
    case 'plus': amount++; break
    case 'half': amount=Math.max(1,Math.floor((game.phase===DEPLOY?game.pool:game.army[source]-1)/2)); break
    case 'max': amount=game.phase===DEPLOY?game.pool:game.army[source]-1; break
  }
  render()
})
home()
