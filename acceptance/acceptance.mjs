#!/usr/bin/env node
// Real WebdriverIO against `tide-xcode webdriver`: the shared Moonlight
// conformance suite, then the Tasks prototype's production views and what the
// endpoint promises beside the profile. Each case starts its own endpoint, as
// a client on this Mac would, and ends it by closing its stdin.
const usage = `usage: node acceptance.mjs --binary <tide-xcode> --tide-host <tide-host> --package <dir> [--built <dir>] [--only <text>] [--list]
Exits 0 when every case passes, 1 when one fails. Each case is one line, ok or not ok;
--built names a build directory of the app template, which a package a case copies starts from;
the transport case also prints {"transport": …}.`
import assert from 'node:assert/strict'
import { spawn, execFileSync } from 'node:child_process'
import { cpSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { createConnection } from 'node:net'
import { homedir, networkInterfaces } from 'node:os'
import { join, resolve } from 'node:path'
import { performance } from 'node:perf_hooks'
import { createInterface } from 'node:readline'
import WebSocket from 'ws'
import { remote, attach } from 'webdriverio'
import { profile, ELEMENT_KEY, addExtensionCommands } from 'moonlight-protocol/conformance/profile.mjs'
import { cases as conformance } from 'moonlight-protocol/conformance/suite.mjs'

const args = process.argv.slice(2)
const given = (name) => { const i = args.indexOf(name); return i < 0 ? undefined : args[i + 1] }
// Paths as absolute ones: the endpoint and its host run from elsewhere.
const opt = (name) => (['--binary', '--tide-host', '--package', '--built'].includes(name) && given(name) ? resolve(given(name)) : given(name))
const SEMANTIC = profile.locatorStrategies[0].name
const SECRET = 'hunter2'
const SENTINEL = 'sentinel-token-7f3a'

// A new directory where scratch/scratch.mbt makes a test's, and named as one,
// its maker's pid in it: scripts/scratch-left.sh removes what a killed run left.
const scratchRoot = process.env.TIDE_CLI_SCRATCH || join(process.env.XDG_CACHE_HOME || join(homedir(), '.cache'), 'tide-xcode-scratch')
mkdirSync(scratchRoot, { recursive: true })
const scratchDir = (name) => mkdtempSync(join(scratchRoot, `tide-xcode-acceptance-${name}.${process.pid}.`))

// Gives the package copied to `pkg` the build it starts from, when one is
// given, so its first build leaves the system's modules out.
const startBuilt = (pkg) => { if (opt('--built')) execFileSync('cp', ['-cR', opt('--built'), join(pkg, '.build')]) }

// The registry of every endpoint started here: their own, so no Moonlight on
// this Mac shows a test's endpoint or registers its app in Factorium.
const stateHome = scratchDir('state')
process.on('exit', () => rmSync(stateHome, { recursive: true, force: true }))

// The endpoint, started as its help says: its first line is where it serves.
async function endpoint({ idle = 600, pkg = opt('--package'), product = 'TasksScenes', env = {} } = {}) {
  const child = spawn(opt('--binary'), [
    'webdriver', '--tide-host', opt('--tide-host'), '--package', pkg, '--product', product, '--idle', String(idle),
  ], { stdio: ['pipe', 'pipe', 'pipe'], env: { ...process.env, XDG_STATE_HOME: stateHome, ...env } })
  const out = []
  const err = []
  const lines = createInterface({ input: child.stdout })
  createInterface({ input: child.stderr }).on('line', (l) => err.push(l))
  const first = await new Promise((resolve, reject) => {
    lines.once('line', resolve)
    child.once('exit', (code) => reject(new Error(`the endpoint exited ${code}: ${err.join('\n')}`)))
  })
  out.push(first)
  lines.on('line', (l) => out.push(l))
  const served = JSON.parse(first)
  if (!served.serving) throw new Error(`the endpoint did not serve: ${first}`)
  const exited = new Promise((resolve) => child.once('exit', (code) => resolve(code)))
  return {
    url: served.serving, served, child, out, err,
    async stop() {
      child.stdin.end()
      const code = await exited
      return { code, answer: JSON.parse(out.at(-1)) }
    },
  }
}

// A WebdriverIO session on the endpoint, its events kept, the profile's
// extension commands added.
async function open(url, capabilities = {}) {
  const u = new URL(url)
  const browser = await remote({
    protocol: 'http', hostname: u.hostname, port: Number(u.port), path: '/',
    logLevel: 'silent', connectionRetryCount: 0,
    capabilities: { webSocketUrl: true, 'moonlight:profile': profile.version, ...capabilities },
  })
  return watch(browser)
}

function watch(browser) {
  const events = []
  for (const e of profile.bidi.events) browser.on(e.name, (params) => events.push({ method: e.name, params }))
  browser.events = events
  return addExtensionCommands(browser)
}

// A second WebdriverIO client on `browser`'s session.
async function attachTo(url, browser) {
  const u = new URL(url)
  return watch(await attach({
    sessionId: browser.sessionId, capabilities: browser.capabilities,
    options: { hostname: u.hostname, port: Number(u.port), protocol: 'http', path: '/', logLevel: 'silent' },
  }))
}

// One command over raw HTTP: { status, value }, for what WebdriverIO does not surface.
async function wire(url, method, path, body) {
  const res = await fetch(url + path, {
    method, headers: { 'content-type': 'application/json' }, ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  })
  return { status: res.status, value: (await res.json()).value }
}

async function until(what, cond, ms = 5000) {
  const end = Date.now() + ms
  while (!(await cond())) {
    if (Date.now() > end) assert.fail(`timed out waiting for ${what}`)
    await new Promise((r) => setTimeout(r, 10))
  }
}

const find = async (b, id) => (await b.findElement(SEMANTIC, id))[ELEMENT_KEY]
const control = async (b, id) => (await b.moonlightInspect()).controls.find((c) => c.semanticId === id)
const actions = (b) => b.events.filter((e) => e.method === 'moonlight:scene.action').map((e) => e.params)
const frames = (b) => b.events.filter((e) => e.method === 'moonlight:scene.frame').map((e) => e.params.frame)

// Every file under `dir`, recursively, with its first bytes.
function files(dir) {
  const found = []
  const walk = (d) => {
    let entries = []
    try { entries = readdirSync(d, { withFileTypes: true }) } catch { return }
    for (const e of entries) {
      const p = join(d, e.name)
      if (e.isDirectory()) walk(p)
      else if (e.isFile()) found.push(p)
    }
  }
  walk(dir)
  return found
}
const isPng = (path) => { try { return readFileSync(path).subarray(1, 4).toString() === 'PNG' } catch { return false } }

const cases = [
  ['passes the shared Moonlight conformance suite, its incompatible client refused', async (ctx) => {
    const e = await ctx.endpoint()
    const failed = []
    for (const [name, run] of conformance) {
      // No `start`: a case that needs a second reference provider beside this
      // one skips itself, as against the suite's own --provider. `command`
      // starts another endpoint, which registers itself and is stopped by
      // SIGTERM.
      const command = [opt('--binary'), 'webdriver', '--tide-host', opt('--tide-host'), '--package', opt('--package'), '--product', 'TasksScenes']
      const c = { url: e.url, opened: [], command: `exec ${command.map((a) => `'${a}'`).join(' ')}` }
      try { await run(c) } catch (error) { if (!error.skip) failed.push(`${name}: ${String(error.message).split('\n')[0]}`) }
      for (const b of c.opened) await b.deleteSession().catch(() => {})
    }
    assert.deepEqual(failed, [], 'every conformance case passes')
    // A client of a profile this provider does not serve gets no session, and
    // is told the versions it does serve.
    await assert.rejects(open(e.url, { 'moonlight:profile': '2.0' }))
    const { status, value } = await wire(e.url, 'POST', '/session', { capabilities: { alwaysMatch: { 'moonlight:profile': '2.0' } } })
    assert.deepEqual([status, value.error, value.data.reason, value.data.supported], [500, 'session not created', 'version-skew', [profile.version]])
  }],

  ['holds the vendored MoonBit binding to the pinned profile', async () => {
    // protocol/profile.generated.mbt is copied from the commit package.json
    // pins: every name the profile defines is in it, as the profile writes it.
    const binding = readFileSync(new URL('../protocol/profile.generated.mbt', import.meta.url), 'utf8')
    const literals = new Set([...binding.matchAll(/"((?:[^"\\]|\\.)*)"/g)].map((m) => m[1]))
    const names = [
      profile.version, profile.vendorPrefix,
      ...profile.capabilities.filter((c) => !c.standard).map((c) => c.name),
      ...profile.features, ...profile.locatorStrategies.map((l) => l.name),
      ...profile.extensions.flatMap((x) => [x.method, x.path]), ...profile.bidi.events.map((e) => e.name),
      ...profile.errors.map((e) => e.code),
      ...Object.values(profile.types).flatMap((t) => t.enum ?? []),
    ]
    assert.deepEqual(names.filter((n) => !literals.has(n)), [], 'names of the profile missing from the binding')
  }],

  ['discovers, selects, resets and changes the variant of the Tasks views, and inspects them', async (ctx) => {
    const e = await ctx.endpoint()
    const b = await open(e.url, { 'moonlight:scenario': 'list-loaded' })
    // The app it shows (profile 1.4): Tasks, with no tide-xcode.json, is named
    // by its prototype, and its source is the repository that holds it.
    const git = (...args) => execFileSync('git', ['-C', opt('--package'), ...args], { encoding: 'utf8' }).trim()
    // A checkout with no remote, as the copy slimfit runs mutants in, is its own origin.
    const root = git('rev-parse', '--show-toplevel')
    assert.deepEqual(b.capabilities['moonlight:app'], { project: 'Tasks', origin: git('config', '--default', `file://${root}`, '--get', 'remote.origin.url'), root })
    const { scenarios } = await b.moonlightListScenarios()
    const ids = scenarios.map((s) => s.id)
    for (const id of ['list-loaded', 'list-long', 'detail', 'settings', 'moonlight.conformance']) assert.ok(ids.includes(id), id)
    const list = scenarios.find((s) => s.id === 'list-loaded')
    const dark = list.variants.find((v) => v.appearance === 'dark')
    let state = await b.moonlightGetState()
    assert.deepEqual([state.scenario, state.generation, state.variant.appearance], ['list-loaded', 1, 'light'])
    const rows = (await b.moonlightInspect()).controls.filter((c) => c.role === 'row').map((c) => c.semanticId)
    assert.deepEqual(rows, ['task-groceries', 'task-dentist', 'task-report'])

    await b.elementSendKeys(await find(b, 'tasks.draft'), 'Water plants')
    assert.equal((await control(b, 'tasks.draft')).value, 'Water plants')
    state = await b.moonlightReset()
    assert.equal(state.generation, 2)
    assert.equal((await control(b, 'tasks.draft')).value, '', 'a reset draws the scenario anew')

    state = await b.moonlightSelect('list-loaded', dark)
    assert.deepEqual([state.generation, state.variant], [3, dark])
    const darkRows = (await b.moonlightInspect()).controls.filter((c) => c.role === 'row')
    assert.deepEqual(darkRows.map((c) => c.semanticId), rows, 'the same semantic IDs in every variant')

    state = await b.moonlightSelect('detail')
    assert.deepEqual([state.scenario, state.variant], ['detail', dark], 'select keeps the variant')
    assert.ok(await control(b, 'detail.toggle'))
  }],

  ['draws a scenario with steps after them, as the host captures it: select then capture has the manifest digest', async (ctx) => {
    // What `inspect` asks the owner to approve is the captures manifest's
    // frame; a session's capture is the only one Moonlight takes as a version.
    // The manifest names a digest as its hex, a Moonlight capture as sha256:<hex>.
    const out = scratchDir('captures')
    ctx.cleanup.push(() => rmSync(out, { recursive: true, force: true }))
    execFileSync(opt('--tide-host'), ['captures', '--package', opt('--package'), '--product', 'TasksScenes', '--out', out], { stdio: ['ignore', 'pipe', 'pipe'] })
    const manifest = JSON.parse(readFileSync(join(out, 'manifest.json'), 'utf8'))
    const drawn = (scenario) => manifest.captures.filter((c) => c.scenario === scenario && c.platform === 'Mac').map((c) => `sha256:${c.sha256}`)
    const steps = drawn('add-task')
    assert.equal(steps.length, 2, 'the macOS host captures add-task in mac-light and mac-dark')
    assert.notDeepEqual(steps, drawn('list-loaded'), 'add-task after its steps is not the list it starts on')
    const e = await ctx.endpoint()
    const b = await open(e.url, { 'moonlight:scenario': 'list-loaded', 'moonlight:target': { platform: 'macos', deviceFamily: 'mac' } })
    try {
      const { variants } = (await b.moonlightListScenarios()).scenarios.find((s) => s.id === 'add-task')
      const live = []
      for (const v of variants) {
        await b.moonlightSelect('add-task', v)
        live.push((await b.moonlightCapture()).digest)
      }
      assert.deepEqual(live, steps, 'select, then capture, draws what the host captures draw')
    } finally { await b.deleteSession() }
    // A session opened on it draws the same.
    const opened = await open(e.url, { 'moonlight:scenario': 'add-task', 'moonlight:target': { platform: 'macos', deviceFamily: 'mac' } })
    try {
      assert.equal((await opened.moonlightCapture()).digest, steps[0], 'a session opened on add-task draws it after its steps')
    } finally { await opened.deleteSession() }
  }],

  ["shows a project in its own variants: each listed apart, and drawn as the captures manifest names it", async (ctx) => {
    // A project `tide-xcode new` wrote, in en and es, on the macOS host: its
    // review matrix, as `evidence` gives it to `captures --variants`.
    const pkg = scratchDir('project')
    ctx.cleanup.push(() => rmSync(pkg, { recursive: true, force: true }))
    cpSync('bench/habit-streaks/app', pkg, { recursive: true, filter: (path) => !path.endsWith('/.build') })
    startBuilt(pkg)
    const matrix = ['light', 'dark'].flatMap((appearance) => ['en', 'es'].map((locale) => ({
      id: `mac-${appearance}-${locale}-large`, platform: 'Mac', width: 1440, height: 900, dark: appearance === 'dark', textSize: 'large', locale,
    })))
    const out = join(pkg, 'captures')
    writeFileSync(join(pkg, 'variants.json'), JSON.stringify(matrix))
    execFileSync(opt('--tide-host'), ['captures', '--package', pkg, '--product', 'HabitStreaksScenes', '--variants', join(pkg, 'variants.json'), '--out', out], { stdio: ['ignore', 'pipe', 'pipe'] })
    const manifest = JSON.parse(readFileSync(join(out, 'manifest.json'), 'utf8'))
    const scenario = 'add-habit'
    const named = Object.fromEntries(manifest.captures.filter((c) => c.scenario === scenario).map((c) => [c.variant, `sha256:${c.sha256}`]))
    const e = await ctx.endpoint({ pkg, product: 'HabitStreaksScenes' })
    const b = await open(e.url, { 'moonlight:scenario': scenario, 'moonlight:target': { platform: 'macos', deviceFamily: 'mac' } })
    try {
      const listed = (await b.moonlightListScenarios()).scenarios.filter((s) => !s.id.startsWith('moonlight.'))
      for (const s of listed) {
        assert.deepEqual(s.variants, matrix.map((v) => ({ locale: v.locale, width: v.width, height: v.height, appearance: v.dark ? 'dark' : 'light', textCategory: v.textSize, id: v.id })), s.id)
      }
      const live = {}
      for (const v of listed.find((s) => s.id === scenario).variants) {
        const state = await b.moonlightSelect(scenario, v)
        assert.deepEqual(state.variant, v, 'the state names the variant as the list does')
        const capture = await b.moonlightCapture()
        assert.deepEqual(capture.state.variant, v)
        live[v.id] = capture.digest
      }
      assert.deepEqual(live, named, 'each is the frame the captures manifest names for it')
      assert.equal(new Set(Object.values(live)).size, matrix.length, 'no two draw alike')
    } finally { await b.deleteSession() }
  }],

  ['clicks, types and scrolls the Tasks list through its own views', async (ctx) => {
    const e = await ctx.endpoint()
    const b = await open(e.url, { 'moonlight:scenario': 'list-loaded' })
    await b.sessionSubscribe({ events: ['moonlight:scene'] })
    const draft = await find(b, 'tasks.draft')
    await b.elementSendKeys(draft, 'Water plants')
    assert.equal(await b.isElementEnabled(await find(b, 'tasks.add')), true, 'typing enabled Add')
    await b.elementClick(await find(b, 'tasks.add'))
    const added = (await b.moonlightInspect()).controls.find((c) => c.label === 'Water plants')
    assert.equal(added?.role, 'row', 'Add made a row of what was typed')
    await until('the click and its outcome', () => actions(b).some((a) => a.action.kind === 'click' && a.action.semanticId === 'tasks.add'))
    assert.ok(actions(b).find((a) => a.action.semanticId === 'tasks.add').outcome.changed.includes(added.semanticId))

    await b.elementSendKeys(draft, 'Milk')
    assert.ok((await b.moonlightInspect()).controls.some((c) => c.label === 'Milk'), 'Enter submits through onSubmit')
    await b.elementSendKeys(draft, 'scratch')
    await b.elementClear(draft)
    assert.equal(await b.getElementText(draft), '')

    await b.moonlightSelect('list-long')
    assert.equal(await control(b, 'task-40'), undefined, 'a row out of view is in no inspection')
    const before = (await control(b, 'task-20')).rect.y
    await b.performActions([{ type: 'wheel', id: 'wheel', actions: [{ type: 'scroll', x: 100, y: 300, deltaX: 0, deltaY: 600 }] }])
    const after = await control(b, 'task-20')
    assert.ok(after.rect.y < before, `the list scrolled: task-20 from ${before} to ${after.rect.y}`)
  }],

  ['keeps an action on its semantic identity through a row reorder and a translation', async (ctx) => {
    const e = await ctx.endpoint()
    const b = await open(e.url, { 'moonlight:scenario': 'list-loaded' })
    await b.sessionSubscribe({ events: ['moonlight:scene.action'] })
    const report = await find(b, 'task-report')
    const y = (await b.getElementRect(report)).y
    await b.elementClick(await find(b, 'task-groceries'))
    await b.elementClick(await find(b, 'detail.delete'))
    assert.ok((await b.getElementRect(report)).y < y, 'the row moved up, its handle still names it')
    await b.elementClick(report)
    assert.equal((await b.moonlightGetState()).scenario, 'list-loaded')
    assert.deepEqual(actions(b).map((a) => a.action.semanticId), ['task-groceries', 'detail.delete', 'task-report'])
    assert.ok(await control(b, 'detail.toggle'), 'the click opened task-report')

    // The same action in another locale names the same target.
    const c = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    await c.sessionSubscribe({ events: ['moonlight:scene.action'] })
    const [en, zh] = (await c.moonlightListScenarios()).scenarios.find((s) => s.id === 'moonlight.conformance').variants
    await c.elementClick(await find(c, 'row:7'))
    const enLabel = await c.getElementComputedLabel(await find(c, 'row:7'))
    await c.moonlightSelect('moonlight.conformance', zh)
    await c.elementClick(await find(c, 'row:7'))
    const zhLabel = await c.getElementComputedLabel(await find(c, 'row:7'))
    assert.deepEqual([enLabel, zhLabel], ['Invoice 7', '发票 7'])
    await until('two actions', () => actions(c).length === 2)
    assert.deepEqual(actions(c).map((a) => a.action), [{ kind: 'click', semanticId: 'row:7', redacted: false }, { kind: 'click', semanticId: 'row:7', redacted: false }])
    assert.deepEqual(actions(c).map((a) => a.state.variant), [en, zh])
  }],

  ['pushes each frame to every attached client, and a reload starts a new generation', async (ctx) => {
    const e = await ctx.endpoint()
    const a = await open(e.url, { 'moonlight:scenario': 'list-loaded' })
    const b = await attachTo(e.url, a)
    await b.sessionSubscribe({ events: ['moonlight:scene.frame', 'moonlight:scene.reloaded'] })
    const start = (await a.moonlightGetState()).frame
    const handle = await find(a, 'task-dentist')
    await a.elementSendKeys(await find(a, 'tasks.draft'), 'Tea')
    await until('the frame at the other client', () => frames(b).includes(start + 1))
    const reloaded = await a.moonlightReload()
    await until('the reload event', () => b.events.some((x) => x.method === 'moonlight:scene.reloaded'))
    const event = b.events.find((x) => x.method === 'moonlight:scene.reloaded').params
    assert.deepEqual([event.previousGeneration, event.state.generation, reloaded.generation], [1, 2, 2])
    assert.equal((await control(a, 'tasks.draft')).value, 'Tea', 'a reload keeps the state')
    const stale = await wire(e.url, 'POST', `/session/${a.sessionId}/element/${encodeURIComponent(handle)}/click`, {})
    assert.deepEqual([stale.status, stale.value.error, stale.value.data.reason, stale.value.data.generation], [404, 'stale element reference', 'stale-generation', 2])
  }],

  ['reloads on a saved source without a restart, and times it', async (ctx) => {
    const pkg = scratchDir('pkg')
    ctx.cleanup.push(() => rmSync(pkg, { recursive: true, force: true }))
    const from = opt('--package')
    for (const part of ['Sources', 'Tests']) cpSync(join(from, part), join(pkg, part), { recursive: true })
    const runtime = join(from, '..', '..')
    writeFileSync(join(pkg, 'Package.swift'), readFileSync(join(from, 'Package.swift'), 'utf8').replace('path: "../.."', `path: ${JSON.stringify(runtime)}`))
    startBuilt(pkg)
    const e = await ctx.endpoint({ pkg })
    const b = await open(e.url, { 'moonlight:scenario': 'list-loaded' })
    await b.sessionSubscribe({ events: ['moonlight:scene.reloaded'] })
    await b.elementSendKeys(await find(b, 'tasks.draft'), 'Kept')
    const screens = join(pkg, 'Sources', 'TasksApp', 'Screens.swift')
    const saved = performance.now()
    writeFileSync(screens, readFileSync(screens, 'utf8').replace('Button("Add")', 'Button("Add task")'))
    await until('the reload of the saved source', () => b.events.some((x) => x.method === 'moonlight:scene.reloaded'), 60000)
    const ms = Math.round(performance.now() - saved)
    const { state } = b.events.find((x) => x.method === 'moonlight:scene.reloaded').params
    assert.deepEqual([state.generation, state.revision], [2, 2])
    assert.equal(await b.getElementComputedLabel(await find(b, 'tasks.add')), 'Add task', 'the new view shows')
    assert.equal((await control(b, 'tasks.draft')).value, 'Kept', 'the state carried over')
    console.log(JSON.stringify({ save_to_reloaded_ms: ms, budget_ms: 3000 }))
  }],

  ['pins a frame with the state it was drawn at while another client makes frames', async (ctx) => {
    const e = await ctx.endpoint()
    const a = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    const pin = async () => (await wire(e.url, 'GET', `/session/${a.sessionId}/tide-xcode/pin`)).value
    const f0 = (await a.moonlightGetState()).frame
    const unselected = await pin()
    const row = await find(a, 'row:42')
    await a.elementClick(row)
    const selected = await pin()
    assert.notEqual(selected.png, unselected.png, 'a selected row looks selected')
    // Another client toggles the row while this one pins: each pin's PNG is the
    // one its frame shows, never a frame before or after it.
    const b = await attachTo(e.url, a)
    let toggling = true
    const toggles = (async () => { while (toggling) await b.elementClick(row) })()
    const pins = []
    for (let i = 0; i < 20; i++) pins.push(await pin())
    toggling = false
    await toggles
    const seen = new Set(pins.map((p) => p.state.frame))
    assert.ok(seen.size > 2, `pins saw frames move: ${[...seen]}`)
    for (const p of pins) {
      const odd = (p.state.frame - f0) % 2 === 1
      assert.equal(p.png, odd ? selected.png : unselected.png, `frame ${p.state.frame} pinned the PNG it shows`)
      assert.deepEqual([p.state.session, p.state.scenario, p.state.revision], [a.sessionId, 'moonlight.conformance', 1])
    }
  }],

  ['keeps the owner session and an agent session apart', async (ctx) => {
    const e = await ctx.endpoint()
    const owner = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    const agent = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    await owner.sessionSubscribe({ events: ['moonlight:scene'] })
    const ownerName = await find(owner, 'name')
    await agent.elementSendKeys(await find(agent, 'name'), 'agent')
    await agent.elementClick(await find(agent, 'row:42'))
    assert.deepEqual([(await control(owner, 'name')).value, (await control(owner, 'row:42')).traits.includes('selected')], ['', false])
    assert.deepEqual(owner.events, [], 'no event of the agent reaches the owner')
    const foreign = await wire(e.url, 'POST', `/session/${agent.sessionId}/element/${encodeURIComponent(ownerName)}/click`, {})
    assert.deepEqual([foreign.status, foreign.value.data.reason], [404, 'foreign-handle'])
    // The session id is the capability: a guessed one is no session, and its
    // socket does not open.
    const guessed = '0'.repeat(32)
    assert.equal((await wire(e.url, 'GET', `/session/${guessed}/moonlight/state`)).status, 404)
    const refused = await new Promise((resolve) => {
      const ws = new WebSocket(`${e.url.replace('http', 'ws')}/session/${guessed}`)
      ws.on('open', () => resolve(false))
      ws.on('error', () => resolve(true))
    })
    assert.ok(refused, 'no socket for a session that is not open')
    assert.notEqual(owner.sessionId, agent.sessionId)
    assert.match(owner.sessionId, /^[0-9a-f]{32}$/)
  }],

  ['reconnects a socket, and tears a session and then the endpoint down', async (ctx) => {
    const e = await ctx.endpoint()
    const b = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    const socket = () => new Promise((resolve) => {
      const ws = new WebSocket(b.capabilities.webSocketUrl)
      ws.messages = []
      ws.on('message', (m) => ws.messages.push(JSON.parse(m)))
      ws.on('open', () => resolve(ws))
    })
    const first = await socket()
    first.send(JSON.stringify({ id: 1, method: 'session.subscribe', params: { events: ['moonlight:scene.frame'] } }))
    await until('the subscription', () => first.messages.length === 1)
    first.close()
    const second = await socket()
    second.send(JSON.stringify({ id: 1, method: 'session.subscribe', params: { events: ['moonlight:scene.frame'] } }))
    await until('the subscription again', () => second.messages.length === 1)
    await b.elementClick(await find(b, 'row:7'))
    await until('a frame on the new socket', () => second.messages.some((m) => m.method === 'moonlight:scene.frame'))
    const closed = new Promise((resolve) => second.on('close', resolve))
    await b.deleteSession()
    await closed
    assert.equal((await wire(e.url, 'GET', `/session/${b.sessionId}/moonlight/state`)).status, 404)
    const host = execFileSync('pgrep', ['-P', String(e.child.pid)]).toString().trim()
    const { code, answer } = await e.stop()
    assert.deepEqual([code, answer.stopped, answer.requests > 0], [0, e.url, true])
    await until('the host to end', () => { try { process.kill(Number(host), 0); return false } catch { return true } })
  }],

  ['ends a session left unused for its lifetime', async (ctx) => {
    const e = await ctx.endpoint({ idle: 1 })
    const b = await open(e.url, { 'moonlight:scenario': 'list-loaded' })
    assert.equal(b.capabilities['tide-xcode:idle'], 1)
    // Asked nothing for longer than its lifetime (each command would renew it),
    // the session is gone, its host scene with it.
    await new Promise((r) => setTimeout(r, 2500))
    const gone = await wire(e.url, 'GET', `/session/${b.sessionId}/moonlight/state`)
    assert.deepEqual([gone.status, gone.value.error], [404, 'invalid session id'])
    await b.deleteSession().catch(() => {})
  }],

  ['listens on loopback alone, and its host neither listens nor takes global input', async (ctx) => {
    const e = await ctx.endpoint()
    assert.equal(new URL(e.url).hostname, '127.0.0.1')
    const port = Number(new URL(e.url).port)
    const lan = Object.values(networkInterfaces()).flat().filter((i) => i && !i.internal && i.family === 'IPv4').map((i) => i.address)
    for (const address of lan) {
      const reached = await new Promise((resolve) => {
        const s = createConnection({ host: address, port }, () => { s.destroy(); resolve(true) })
        s.setTimeout(1000, () => { s.destroy(); resolve(false) })
        s.on('error', () => resolve(false))
      })
      assert.equal(reached, false, `the endpoint is not reachable at ${address}`)
    }
    // With no session it runs no host (ADR 0033); pgrep exits 1 on none.
    assert.throws(() => execFileSync('pgrep', ['-P', String(e.child.pid)]), { status: 1 })
    const b = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    const host = execFileSync('pgrep', ['-P', String(e.child.pid)]).toString().trim()
    let sockets = ''
    try { sockets = execFileSync('lsof', ['-a', '-p', host, '-i'], { stdio: ['ignore', 'pipe', 'ignore'] }).toString() } catch {}
    assert.equal(sockets, '', 'the host has no network socket')
    // Input goes to the session's own views: a press lands in the session
    // while the pointer on the desktop stays where it was.
    await b.performActions([{ type: 'pointer', id: 'p', actions: [{ type: 'pointerMove', x: 20, y: 400 }, { type: 'pointerDown', button: 0 }, { type: 'pointerUp', button: 0 }] }])
    assert.equal(await b.isElementSelected(await find(b, 'row:42')), true)
  }],

  ['leaks no secret: typed into a secure field, or in its environment', async (ctx) => {
    const e = await ctx.endpoint({ env: { TIDE_XCODE_TEST_TOKEN: SENTINEL } })
    const b = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    await b.sessionSubscribe({ events: ['moonlight:scene'] })
    const secret = await find(b, 'secret')
    await b.elementSendKeys(secret, SECRET)
    await b.elementSendKeys(await find(b, 'name'), 'alice')
    await b.elementClick(await find(b, 'submit'))
    const answers = [
      await b.getElementText(secret), await b.moonlightInspect(), await b.moonlightGetState(), b.capabilities,
      (await wire(e.url, 'GET', '/status')).value, (await wire(e.url, 'GET', `/session/${b.sessionId}/tide-xcode/pin`)).value.state,
    ]
    await until('three actions', () => actions(b).length === 3)
    assert.deepEqual(actions(b)[0].action, { kind: 'type', semanticId: 'secret', redacted: true })
    await b.deleteSession()
    await e.stop()
    const everything = JSON.stringify([answers, b.events, e.out, e.err])
    for (const s of [SECRET, SENTINEL]) assert.ok(!everything.includes(s), `${s} never leaves the provider`)
  }],

  ['writes no live image anywhere', async (ctx) => {
    const scratch = scratchDir('tmp')
    ctx.cleanup.push(() => rmSync(scratch, { recursive: true, force: true }))
    const watched = [scratch, opt('--package'), process.cwd()]
    const before = new Set(watched.flatMap(files))
    const e = await ctx.endpoint({ env: { TMPDIR: `${scratch}/` } })
    const b = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    for (let i = 0; i < 3; i++) {
      await b.takeScreenshot()
      await b.takeElementScreenshot(await find(b, 'submit'))
      await wire(e.url, 'GET', `/session/${b.sessionId}/tide-xcode/pin`)
    }
    const during = watched.flatMap(files).filter((f) => !before.has(f) && isPng(f))
    await b.deleteSession()
    await e.stop()
    const after = watched.flatMap(files).filter((f) => !before.has(f) && isPng(f))
    assert.deepEqual([during, after], [[], []], 'frames stay in memory')
  }],

  ['measures transport apart from the host', async (ctx) => {
    const e = await ctx.endpoint()
    const b = await open(e.url, { 'moonlight:scenario': 'moonlight.conformance' })
    const row = await find(b, 'row:42')
    const kinds = {
      click: [/\/click$/, () => b.elementClick(row)],
      inspect: [/\/inspect$/, () => b.moonlightInspect()],
      screenshot: [/\/screenshot$/, () => b.takeScreenshot()],
    }
    const stat = (xs) => { const s = [...xs].sort((x, y) => x - y); return { n: s.length, median: +s[Math.floor(s.length / 2)].toFixed(2), p95: +s[Math.floor(s.length * 0.95)].toFixed(2) } }
    for (let i = 0; i < 2; i++) for (const [, act] of Object.values(kinds)) await act()
    // One round: 30 requests of each kind, interleaved.
    const round = async () => {
      e.err.length = 0
      const client = Object.fromEntries(Object.keys(kinds).map((k) => [k, []]))
      for (let i = 0; i < 30; i++) {
        for (const [kind, [, act]] of Object.entries(kinds)) { const t = performance.now(); await act(); client[kind].push(performance.now() - t) }
      }
      // The endpoint writes a request's line after its reply.
      const rows = (re) => e.err.map((l) => JSON.parse(l)).filter((l) => re.test(l.path))
      await until('every request logged', () => Object.values(kinds).every(([re]) => rows(re).length === 30))
      const report = {}
      for (const [kind, [re]] of Object.entries(kinds)) {
        const logged = rows(re)
        report[kind] = {
          client_ms: stat(client[kind]),
          host_ms: stat(logged.map((l) => l.host_ms)),
          // What the endpoint adds to a reply, timed where it is spent: its
          // own milliseconds on the request less the host's. The client's
          // round trip less the host's (transport_ms) also holds the
          // client's and the wire's, and every scheduling hop of a loaded
          // host between them: reported, not judged.
          added_ms: stat(logged.map((l) => l.ms - l.host_ms)),
          transport_ms: stat(client[kind].map((ms, i) => ms - logged[i].host_ms)),
        }
      }
      return report
    }
    // Judged on the median of a settled round: a delay the endpoint adds to
    // every reply moves the median of every round, while a loaded host
    // stalls some samples (the tail, p95, reported) or some rounds, so a
    // round over the bound is taken again, at most three times in all.
    const settled = (r) => Object.values(r).every((k) => k.added_ms.median < 50)
    const rounds = []
    do rounds.push(await round())
    while (!settled(rounds.at(-1)) && rounds.length < 3)
    console.log(JSON.stringify({ transport: rounds }))
    const said = rounds.map((r, i) => `round ${i + 1}: ` + Object.entries(r).map(([kind, k]) => `${kind} added median ${k.added_ms.median} p95 ${k.added_ms.p95} ms (client less host median ${k.transport_ms.median} p95 ${k.transport_ms.p95})`).join(', ')).join('; ')
    assert.ok(settled(rounds.at(-1)), `the endpoint adds 50 ms or more to a reply in each of ${rounds.length} rounds: ${said}`)
  }],
  ["drives the app template's own controls, each by its own semantic ID, in every scenario", async (ctx) => {
    // The package `tide-xcode new` writes, as templates/app holds it: what a
    // recording of its core flows acts on (`trot-cli explore record`).
    const e = await ctx.endpoint({ pkg: resolve('templates/app'), product: 'TideStarterScenes' })
    const b = await open(e.url)
    try {
      const own = {
        'list-loaded': ['items.add', 'item-first', 'item-second', 'item-third'],
        detail: ['detail.edit', 'detail.toggle', 'detail.delete'],
        'new-item': ['editor.title-field', 'editor.note-field', 'editor.cancel', 'editor.save'],
        'delete-item': ['item-first', 'item-third', 'items.undo'],
      }
      // The protocol's conformance scene, served beside it, has its twin on purpose.
      const scenarios = (await b.moonlightListScenarios()).scenarios.filter((s) => !s.id.startsWith('moonlight.'))
      // The scenarios of the core flows `tide-xcode new` declares.
      for (const flow of ['add-item', 'edit-item', 'complete-item']) assert.ok(scenarios.some((s) => s.id === flow), flow)
      for (const { id } of scenarios) {
        await b.moonlightSelect(id)
        const drawn = (await b.moonlightInspect()).controls.filter((c) => !c.traits.includes('offscreen'))
        const ids = drawn.map((c) => c.semanticId)
        assert.deepEqual(ids.filter((x, i) => ids.indexOf(x) !== i), [], `${id}: no two drawn controls carry one semantic ID`)
        for (const want of own[id] ?? []) assert.ok(ids.includes(want), `${id}: ${want} is drawn, by its own ID: ${ids}`)
        // Whether an item is done is the row's and the toggle's value, so a
        // recorded completion has an outcome to expect.
        const value = (sid) => drawn.find((c) => c.semanticId === sid)?.value
        if (id === 'list-loaded') assert.deepEqual(['item-first', 'item-second'].map(value), ['Not done', 'Done'])
        if (id === 'detail') assert.equal(value('detail.toggle'), 'Not done')
        // Add asks for no title first: no list screen draws a field, and the
        // opened item is read, its fields behind Edit.
        if (id.startsWith('list-') || id === 'detail') assert.deepEqual(drawn.filter((c) => c.traits.includes('textField')).map((c) => c.semanticId), [], `${id}: no field on the list`)
      }
    } finally { await b.deleteSession() }
  }],

  ["draws every scenario of the app template as the host's captures do", async (ctx) => {
    // A Mac toolbar's symbol is drawn otherwise before its window's elements
    // are read than after: a session has read them, so a capture must have.
    const out = scratchDir('captures')
    ctx.cleanup.push(() => rmSync(out, { recursive: true, force: true }))
    const app = { pkg: resolve('templates/app'), product: 'TideStarterScenes' }
    execFileSync(opt('--tide-host'), ['captures', '--package', app.pkg, '--product', app.product, '--targets', 'macOS', '--out', out], { stdio: ['ignore', 'pipe', 'pipe'] })
    const { captures } = JSON.parse(readFileSync(join(out, 'manifest.json'), 'utf8'))
    const named = Object.fromEntries(captures.filter((c) => c.variant === 'mac-light').map((c) => [c.scenario, `sha256:${c.sha256}`]))
    const e = await ctx.endpoint(app)
    const b = await open(e.url, { 'moonlight:scenario': 'list-loaded' })
    try {
      const shown = {}
      for (const scenario of Object.keys(named)) {
        await b.moonlightSelect(scenario)
        shown[scenario] = (await b.moonlightCapture()).digest
      }
      assert.deepEqual(shown, named, 'each is the frame the captures manifest names')
    } finally { await b.deleteSession() }
  }],

  ["adds with the app template's +, which opens the editor's sheet; its Add puts the item in the list", async (ctx) => {
    const e = await ctx.endpoint({ pkg: resolve('templates/app'), product: 'TideStarterScenes' })
    const b = await open(e.url, { 'moonlight:scenario': 'list-loaded' })
    try {
      await b.elementClick(await find(b, 'items.add'))
      const field = await control(b, 'editor.title-field')
      assert.ok(field?.traits.includes('textField'), 'the + opened the editor, its title a field')
      await b.elementSendKeys(await find(b, 'editor.title-field'), 'Water plants')
      assert.equal((await control(b, 'editor.title-field'))?.value, 'Water plants')
      await b.elementClick(await find(b, 'editor.save'))
      // Back on the list, the new item its last row; no field is left.
      const drawn = (await b.moonlightInspect()).controls
      assert.equal(drawn.find((c) => c.semanticId === 'item-1')?.label, 'Water plants', `${drawn.map((c) => c.semanticId)}`)
      assert.deepEqual(drawn.filter((c) => c.traits.includes('textField')).map((c) => c.semanticId), [], 'the sheet closed')
    } finally { await b.deleteSession() }
  }],

]

if (args.includes('--help')) { console.log(usage); process.exit(0) }
if (args.includes('--list')) { console.log(cases.map(([n]) => n).join('\n')); process.exit(0) }
for (const name of ['--binary', '--tide-host', '--package']) if (!opt(name)) { console.error(usage); process.exit(2) }
const selected = cases.filter(([name]) => !opt('--only') || name.includes(opt('--only')))
if (selected.length === 0) { console.error(`no case matches ${opt('--only')}`); process.exit(2) }
let failed = 0
for (const [i, [name, run]] of selected.entries()) {
  const started = []
  const ctx = {
    cleanup: [],
    async endpoint(o) { const e = await endpoint(o); started.push(e); return e },
  }
  const t = performance.now()
  let error
  try { await run(ctx) } catch (x) { error = x }
  for (const e of started) if (e.child.exitCode === null) await e.stop().catch(() => {})
  for (const f of ctx.cleanup) f()
  const ms = Math.round(performance.now() - t)
  if (error) {
    failed++
    console.log(`not ok ${i + 1} - ${name} (${ms} ms)\n  ${String(error.stack ?? error).split('\n').slice(0, 6).join('\n  ')}`)
    for (const e of started) if (e.err.some((l) => !l.startsWith('{'))) console.log(`  endpoint stderr: ${e.err.filter((l) => !l.startsWith('{')).slice(0, 10).join('\n  ')}`)
  } else console.log(`ok ${i + 1} - ${name} (${ms} ms)`)
}
process.exit(failed ? 1 : 0)
