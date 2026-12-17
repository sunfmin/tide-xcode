#!/usr/bin/env node
// Makes verdicts.json here: what the installed `moonlight verdicts` answers
// after the owner decides each of TodoTide's subjects alone in Moonlight's
// page and signs them with one press of a passkey, Chromium's virtual
// authenticator, as Moonlight's own browser test does. Run it again when
// Moonlight's group form changes:
//
//   node fixtures/verdict-group/make.mjs <dir holding node_modules/playwright-core>
//
// It uses a store, a server and a browser of its own, and removes them.
import {execFileSync,spawn} from 'node:child_process'
import {once} from 'node:events'
import {createHash} from 'node:crypto'
import {cpSync,mkdirSync,mkdtempSync,rmSync,writeFileSync} from 'node:fs'
import {createRequire} from 'node:module'
import {tmpdir} from 'node:os'
import {dirname,join} from 'node:path'
import {fileURLToPath} from 'node:url'

const here=dirname(fileURLToPath(import.meta.url))
const {chromium}=createRequire(join(process.argv[2]??'.','package.json'))('playwright-core')
const moonlight=execFileSync('/bin/sh',['-c','command -v moonlight'],{encoding:'utf8'}).trim()
const cwd=mkdtempSync(join(tmpdir(),'verdict-group-'))
const env={...process.env,MOONLIGHT_DB:join(cwd,'moonlight.db'),FACTORIUM_DB:join(cwd,'tracker.json'),
  XDG_STATE_HOME:join(cwd,'state')}
const cli=(...args)=>JSON.parse(execFileSync(moonlight,args,{cwd,env,encoding:'utf8',timeout:30000}))
const target={platform:'ios',deviceFamily:'iphone'}
const runtime={...target,environment:'device',osVersion:'27.2'}

// TodoTide's repository: two flows of a trot-cli ledger, bound to the
// iPhone and last replayed green on one. Copied beside verdicts.json, for
// the test to read them as tide-xcode does.
const repo=join(cwd,'todo-tide')
for(const flow of ['edit-item','complete-item']) {
  mkdirSync(join(repo,'qa/flows',flow),{recursive:true})
  mkdirSync(join(repo,'e2e'),{recursive:true})
  writeFileSync(join(repo,'qa/flows',flow,'flow.json'),JSON.stringify({kind:'trot-cli.flow',version:1,name:flow,
    title:flow,description:flow,engine:'scene',script:`e2e/${flow}.spec.ts`,target,steps:[
      {name:'Open',description:'Open the item',screen:'list',state:'opened'},
      {name:'Finish',description:`The item after ${flow}`,screen:'list',state:flow}]}))
  writeFileSync(join(repo,'qa/flows',flow,'replay.json'),JSON.stringify({kind:'trot-cli.replay',version:1,
    commit:'f682909',verdict:'green',findings:[],pictures:[],target,runtime}))
  writeFileSync(join(repo,'e2e',`${flow}.spec.ts`),`await $('~${flow}').click()\n`)
}
execFileSync('git',['init','-q'],{cwd:repo})
execFileSync('git',['remote','add','origin','https://example.invalid/TodoTide.git'],{cwd:repo})

const browser=await chromium.launch()
let server
try {
  // The shots: the screens of the wbtest's `shots`, each a capture of its own.
  const page=await browser.newPage({viewport:{width:200,height:300},deviceScaleFactor:2})
  const shots=[['Editor','edit-item','iPhone-light-en','#f4f4f4'],['Editor','edit-item','iPhone-dark-en','#202020'],
    ['List','complete-item','iPhone-light-en','#e8f0ff']]
  cli('unbind','TodoTide')
  const made=[]
  for(const [i,[screen,scenario,variant,colour]] of shots.entries()) {
    await page.setContent(`<body style="margin:0;background:${colour}"><h1>${screen}</h1></body>`)
    const png=await page.screenshot()
    const file=join(cwd,`${i}.json`)
    writeFileSync(file,JSON.stringify({state:{provider:'tide-xcode',session:'s1',scenario,variant,generation:1,
      revision:1,frame:1,observation:{target,runtime,textCategory:'large',bounds:{x:0,y:0,width:200,height:300},
      scale:2,limitations:[]}},image:png.toString('base64'),
      digest:'sha256:'+createHash('sha256').update(png).digest('hex'),pixelWidth:400,pixelHeight:600}))
    made.push(...cli('ingest','TodoTide','--repo',repo,'--shot',`${screen}=${file}`).versions)
  }
  await page.close()

  server=spawn(moonlight,['serve','--port','0'],{cwd,env,stdio:['ignore','pipe','inherit']})
  const [data]=await once(server.stdout,'data',{signal:AbortSignal.timeout(15000)})
  const url=JSON.parse(data).url
  const owner=await browser.newPage({viewport:{width:1280,height:844}})
  owner.setDefaultTimeout(30000)
  const cdp=await owner.context().newCDPSession(owner)
  await cdp.send('WebAuthn.enable')
  await cdp.send('WebAuthn.addVirtualAuthenticator',{options:{protocol:'ctap2',transport:'internal',
    hasResidentKey:true,hasUserVerification:true,isUserVerified:true,automaticPresenceSimulation:true}})
  // The owner decides each subject alone: a screen at a time, then each flow.
  for(const v of made) {
    await owner.goto(`${url}/#page=project%2FTodoTide&version=${v.id}`)
    await owner.waitForSelector('.notes .verdict.open')
    await owner.click('.tools .approve')
    await owner.waitForSelector('.notes .verdict.pending')
  }
  await owner.goto(`${url}/#page=project%2FTodoTide`)
  await owner.waitForSelector('.flows .flow')
  for(let i=0;i<2;i++) {
    await owner.locator('.flows .flow').nth(i).locator('.approve').click()
    await owner.waitForFunction(n=>document.querySelectorAll('.flows .verdict.pending').length===n,i+1)
  }
  // One press signs them all (and enrolls the passkey, the first time).
  await owner.click('.verdict.pending .go')
  await owner.waitForSelector('.signing .queue')
  await owner.click('.seal .press')
  await owner.waitForSelector('.signing .empty')
  const answer=cli('verdicts')
  if(answer.verdicts.length!==5||new Set(answer.verdicts.map(v=>v.evidence.group)).size!==1||
    answer.verdicts.some(v=>!v.verified||v.evidence.group===''))
    throw new Error(`not one group of 5 verified verdicts: ${JSON.stringify(answer)}`)
  writeFileSync(join(here,'verdicts.json'),JSON.stringify(answer,null,2)+'\n')
  rmSync(join(here,'qa'),{recursive:true,force:true})
  rmSync(join(here,'e2e'),{recursive:true,force:true})
  cpSync(join(repo,'qa'),join(here,'qa'),{recursive:true})
  cpSync(join(repo,'e2e'),join(here,'e2e'),{recursive:true})
  console.log(`wrote ${join(here,'verdicts.json')}: ${answer.verdicts.length} verdicts signed in one group`)
} finally {
  server?.kill('SIGTERM')
  await browser.close()
  rmSync(cwd,{recursive:true,force:true})
}
