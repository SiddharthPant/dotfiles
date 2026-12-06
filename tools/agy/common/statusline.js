#!/usr/bin/env node
// Antigravity CLI custom statusline (mirrors ~/.claude/statusline.js with AGY metrics & cyan accent)
// Line 1: -> :<cwd> (<branch>*) ⇡ ahead ⇣ behind · <conversation_title>
// Line 2: <state> · <model> · effort · mode · sandbox · [vim] · [tier] · version
// Line 3: last request tokens (↑ in ↻ cache ↓ out) · cache hit % · cumulative session tokens
// Line 4: context window bar · used/size · free · [>200k]
// Line 5: cost · wall time · subagents/tasks/artifacts · quota buckets
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');

const c = (code, s) => `\x1b[${code}m${s}\x1b[0m`;
const fmt = n => n >= 1e6 ? (n / 1e6).toFixed(1) + 'M' : n >= 1e3 ? (n / 1e3).toFixed(1) + 'k' : String(n);
const dur = secs => {
  secs = Math.max(0, Math.round(secs));
  const dd = Math.floor(secs / 86400);
  const h = Math.floor((secs % 86400) / 3600);
  const m = Math.floor((secs % 3600) / 60);
  const s = secs % 60;
  return dd ? `${dd}d${h}h` : h ? `${h}h${m}m` : m ? `${m}m${s}s` : `${s}s`;
};
const pctColor = p => p >= 80 ? '31' : p >= 50 ? '33' : '32';
const cacheColor = p => p >= 60 ? '32' : p >= 25 ? '33' : '31';

const git = (cwd, ...args) => {
  try {
    return execFileSync('git', ['-C', cwd, '--no-optional-locks', ...args], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
      timeout: 800,
    }).trim();
  } catch {
    return '';
  }
};

function trackWallTime(convId, now) {
  if (!convId) return 0;
  const file = path.join(os.tmpdir(), 'agy-statusline-sessions.json');
  let map = {};
  try {
    map = JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch {}
  if (!map[convId]) {
    map[convId] = now;
    // Prune entries older than 24h
    for (const [k, ts] of Object.entries(map)) {
      if (now - ts > 86400) delete map[k];
    }
    try {
      fs.writeFileSync(file, JSON.stringify(map));
    } catch {}
  }
  return Math.max(0, now - map[convId]);
}

function shortBucketName(key) {
  return key
    .replace(/^gemini[-_]/i, '')
    .replace(/^antigravity[-_]/i, '')
    .replace(/[-_]?quota$/i, '')
    .replace(/[-_]/g, ' ');
}

let d = {};
try {
  const raw = fs.readFileSync(0, 'utf8').trim();
  if (raw) d = JSON.parse(raw);
} catch {}

const now = Date.now() / 1000;
const sep = c('90', ' · ');
const cwd = d.workspace?.current_dir || d.cwd || process.cwd();

// Line 1: -> :<cwd> (<branch>*) ⇡ ahead ⇣ behind · <conversation_title>
let gitInfo = '';
if (!d.vcs || d.vcs.type === 'git') {
  const branch = git(cwd, 'symbolic-ref', '--short', 'HEAD')
    || git(cwd, 'rev-parse', '--short', 'HEAD')
    || d.vcs?.branch
    || '';
  if (branch) {
    const dirty = git(cwd, 'status', '--porcelain') ? '*' : (d.vcs?.dirty ? '*' : '');
    gitInfo = ` (${branch}${dirty})`;
    const counts = git(cwd, 'rev-list', '--left-right', '--count', '@{upstream}...HEAD');
    if (counts) {
      const [behind, ahead] = counts.split(/\s+/).map(Number);
      if (ahead) gitInfo += ` ⇡ ${ahead}`;
      if (behind) gitInfo += ` ⇣ ${behind}`;
    }
  }
} else if (d.vcs?.branch) {
  gitInfo = ` (${d.vcs.branch}${d.vcs.dirty ? '*' : ''})`;
}

let line1 = `${c('01;32', '->')} :${c('01;34', cwd)}${c('91', gitInfo)}`;
if (d.conversation_title) line1 += sep + c('03;37', d.conversation_title);

// Line 2: state · model · effort · cycle_mode · sandbox · [vim] · [tier] · version
const meta = [];
const stateMap = {
  idle:           c('01;92', '● ready'),
  working:        c('01;96', '◆ working'),
  tool_use:       c('01;95', '⚙ tool'),
  reviewing:      c('01;93', '◎ review'),
  authenticating: c('33',    '… auth'),
  initializing:   c('90',    '… init'),
  error:          c('01;91', '✗ error'),
};
if (d.agent_state) {
  meta.push(stateMap[d.agent_state] || c('37', d.agent_state));
}
meta.push(c('01;96', d.model?.display_name || d.model?.id || '?'));
if (d.model?.effort) meta.push(`effort ${c('36', d.model.effort)}`);
if (d.cycle_mode) {
  const modeColors = { plan: '01;33', auto: '32', 'accept-edits': '36' };
  meta.push(`mode ${c(modeColors[d.cycle_mode] || '36', d.cycle_mode)}`);
}
if (d.sandbox) {
  meta.push(d.sandbox.enabled ? c('32', 'sandbox ON') : c('90', 'sandbox off'));
}
if (d.vim?.mode) meta.push(c('01;35', d.vim.mode));
if (d.agent?.name) meta.push(c('35', `@${d.agent.name}`));
if (d.plan_tier) meta.push(c('90', d.plan_tier));
if (d.version) meta.push(c('90', `v${d.version}`));

// Line 3: last request tokens · last-turn cache hit % · cumulative session tokens
const tok = [];
const cw = d.context_window;
const u = cw?.current_usage;
if (u) {
  const uncached = (u.input_tokens || 0) + (u.cache_creation_input_tokens || 0);
  const cached = u.cache_read_input_tokens || 0;
  const out = u.output_tokens || 0;
  tok.push(`↑ ${fmt(uncached)}  ↻ ${fmt(cached)}  ↓ ${fmt(out)}`);
  const denom = uncached + cached;
  if (denom > 0) {
    const hitPct = Math.round((cached / denom) * 100);
    tok.push(c(cacheColor(hitPct), `cache ${hitPct}%`));
  }
}
if (cw && (cw.total_input_tokens || cw.total_output_tokens)) {
  tok.push(c('90', `Σ ↑${fmt(cw.total_input_tokens || 0)} ↓${fmt(cw.total_output_tokens || 0)}`));
}

// Line 4: context bar · used/size · free · >200k
const ctx = [];
if (cw?.context_window_size) {
  const used = u
    ? (u.input_tokens || 0) + (u.cache_creation_input_tokens || 0) + (u.cache_read_input_tokens || 0)
    : Math.round(((cw.used_percentage || 0) / 100) * cw.context_window_size);
  const pctRaw = cw.used_percentage != null ? cw.used_percentage : (used / cw.context_window_size) * 100;
  const pct = Math.min(100, Math.max(0, Math.round(pctRaw)));
  const color = pctColor(pct);
  const filled = Math.min(10, Math.round(pct / 10));
  ctx.push(`ctx ${c(color, '█'.repeat(filled))}${c('90', '░'.repeat(10 - filled))} ${c(color, pct + '%')}`);
  ctx.push(`${fmt(used)}/${fmt(cw.context_window_size)}`);
  ctx.push(`${fmt(Math.max(0, cw.context_window_size - used))} free`);
  if (d.exceeds_200k_tokens) ctx.push(c('33', '>200k'));
}

// Line 5: cost · wall time · subagents/tasks/artifacts/queued · quota buckets
const sess = [];
const cost = d.cost;
if (cost && cost.total_usd != null) {
  const prefix = cost.estimated ? '≈ ' : '';
  let costStr = c('33', `${prefix}$${Number(cost.total_usd).toFixed(2)}`) + c('90', ' API');
  if (cost.subagent_usd && cost.subagent_usd > 0) {
    costStr += c('90', ` (+sub $${Number(cost.subagent_usd).toFixed(2)})`);
  }
  sess.push(costStr);
}

const wallSecs = trackWallTime(d.conversation_id || d.session_id, now);
if (wallSecs > 0) sess.push(`⏱ ${dur(wallSecs)}`);

if (Array.isArray(d.subagents) && d.subagents.length > 0) {
  const running = d.subagents.filter(s => s && s.status === 'running').length;
  sess.push(running > 0
    ? c('36', `agents ${running}/${d.subagents.length}`)
    : c('90', `agents ${d.subagents.length}`));
}
if (d.task_count > 0) sess.push(c('36', `tasks ${d.task_count}`));
if (d.artifact_count > 0) sess.push(c('90', `artifacts ${d.artifact_count}`));
if (d.pending_input_count > 0) sess.push(c('33', `queued ${d.pending_input_count}`));
if (d.tool_confirmation_pending) sess.push(c('01;33', 'confirm?'));

if (d.quota && typeof d.quota === 'object') {
  for (const [bucket, q] of Object.entries(d.quota)) {
    if (!q || q.disabled) continue;
    const label = shortBucketName(bucket);
    let resetSecs = q.reset_in_seconds;
    if (resetSecs == null && q.reset_time) {
      const parsed = Date.parse(q.reset_time);
      if (!Number.isNaN(parsed)) resetSecs = (parsed / 1000) - now;
    }
    const reset = resetSecs != null && resetSecs > 0 ? c('90', ` (resets ${dur(resetSecs)})`) : '';
    if (typeof q.remaining_fraction === 'number') {
      const usedPct = Math.min(100, Math.max(0, Math.round((1 - q.remaining_fraction) * 100)));
      sess.push(`${label} ${c(pctColor(usedPct), usedPct + '%')}${reset}`);
    } else if (q.remaining_amount != null) {
      sess.push(`${label} ${c('36', String(q.remaining_amount))}${reset}`);
    }
  }
}

const lines = [line1, meta.join(sep), tok.join(sep), ctx.join(sep), sess.join(sep)].filter(Boolean);
process.stdout.write(lines.join('\n'));
