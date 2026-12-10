import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const IGNORED_DIR_PREFIXES = [
  '.agents/',
  '.ai/',
  '.taste-skill/',
  '.vscode/',
  'architecture/',
  'app_architecture/',
  'backend_architecture/',
  'docs/',
  'weekly_reports/',
  'backups/',
];

const IGNORED_BASENAMES = new Set([
  'readme.md',
  'changelog.md',
  'contributing.md',
  'license',
  'license.md',
  'license.txt',
  'notice',
  'notice.md',
  'notice.txt',
]);

const APP_DIR_CATEGORIES = [
  ['SmartSpace_Backend/', 'app-backend'],
  ['smartspace_admin/', 'app-admin'],
  ['smartspace_client/', 'app-client'],
  ['smartspace_staff/', 'app-staff'],
  ['mobile_shared/', 'app-shared'],
  ['playwright/', 'automation-tests'],
  ['deploy/', 'deploy-config'],
];

const ROOT_CONFIG_EXACT = new Set([
  'package.json',
  'package-lock.json',
  'pnpm-lock.yaml',
  'yarn.lock',
  'pubspec.yaml',
  'pubspec.lock',
  'analysis_options.yaml',
  'melos.yaml',
  'l10n.yaml',
  'Makefile',
  'Dockerfile',
  '.dockerignore',
  'pom.xml',
  'gradle.properties',
  'settings.gradle',
  'settings.gradle.kts',
  'build.gradle',
  'build.gradle.kts',
  'tsconfig.json',
  'jsconfig.json',
  '.npmrc',
  '.nvmrc',
  '.node-version',
  '.env.example',
  '.env.ci',
  '.env.test',
]);

const ROOT_CONFIG_PATTERNS = [
  /^docker-compose(\.[^/]+)?\.ya?ml$/i,
  /^compose(\.[^/]+)?\.ya?ml$/i,
  /^Dockerfile(\.[^/]+)?$/i,
  /^[^/]+\.Dockerfile$/i,
  /^[^/]+\.config\.[^/]+$/i,
  /^[^/]+\.conf$/i,
  /^tsconfig\.[^/]+\.json$/i,
  /^[^/]+\.gradle(\.kts)?$/i,
  /^[^/]+\.toml$/i,
  /^\.(eslintrc|prettierrc|babelrc)(\.[^/]+)?$/i,
  /^[^/]+\.(ps1|sh)$/i,
];

const IGNORED_ROOT_SCRIPTS = new Set([
  'buildapkdebug.ps1',
  'buildapkrelease.ps1',
  'installapkdebug.ps1',
  'installapkrelease.ps1',
  'update_ip.ps1',
]);

const ALL_TARGETS = ['backend', 'admin', 'staff', 'client'];

/**
 * Normalizes a repository-relative path using forward slashes and stripping leading `./`.
 * @param {string} rawPath
 * @returns {string}
 */
export function normalizePath(rawPath) {
  return String(rawPath || '')
    .trim()
    .replace(/\\/g, '/')
    .replace(/^\.\//, '');
}

/**
 * Classifies a single repository-relative path as triggering CI tests or ignored.
 * Order of rules ensures CI/CD always runs, documentation directories & markdown docs are ignored,
 * and application/deploy/root config files trigger tests.
 * @param {string} rawPath
 * @returns {{ path: string, trigger: boolean, category: string }}
 */
export function classifyFile(rawPath) {
  const p = normalizePath(rawPath);
  if (!p) {
    return { path: '', trigger: false, category: 'empty' };
  }

  // Rule 1: CI/CD unconditional trigger
  if (p.startsWith('.github/')) {
    return { path: p, trigger: true, category: 'ci-cd' };
  }

  // Rule 2: Ignored documentation & non-code directories (before extension/root rules)
  for (const prefix of IGNORED_DIR_PREFIXES) {
    if (p.startsWith(prefix)) {
      return { path: p, trigger: false, category: 'docs-dir' };
    }
  }

  // Rule 3: Markdown & license/notice docs anywhere outside .github/
  const basename = p.slice(p.lastIndexOf('/') + 1).toLowerCase();
  if (IGNORED_BASENAMES.has(basename) || /\.mdx?$/i.test(p)) {
    return { path: p, trigger: false, category: 'markdown-doc' };
  }

  // Rule 4: Application source, test automation & deploy directories
  for (const [prefix, category] of APP_DIR_CATEGORIES) {
    if (p.startsWith(prefix)) {
      return { path: p, trigger: true, category };
    }
  }

  // Rule 5: Local-only Windows APK/IP helper scripts at root
  if (!p.includes('/') && IGNORED_ROOT_SCRIPTS.has(p.toLowerCase())) {
    return { path: p, trigger: false, category: 'local-script' };
  }

  // Rule 6: Root-level config & build/test scripts
  if (!p.includes('/')) {
    if (ROOT_CONFIG_EXACT.has(p) || ROOT_CONFIG_PATTERNS.some((re) => re.test(p))) {
      return { path: p, trigger: true, category: 'root-config' };
    }
  }

  // Rule 7: Default ignore for other non-allowlisted root files/assets
  return { path: p, trigger: false, category: 'non-trigger' };
}

/**
 * Resolves which test targets are impacted by a single triggering file.
 * @param {{ path: string, category: string }} item
 * @returns {string[]}
 */
export function getImpactedTargets(item) {
  const { path: p, category } = item;
  switch (category) {
    case 'app-shared':
      return ['admin', 'staff', 'client'];
    case 'app-admin':
      return ['admin'];
    case 'app-staff':
      return ['staff'];
    case 'app-client':
      return ['client'];
    case 'automation-tests':
      if (p.startsWith('playwright/backend/')) return ['backend'];
      if (p.startsWith('playwright/admin/')) return ['admin'];
      if (p.startsWith('playwright/staff/')) return ['staff'];
      if (p.startsWith('playwright/client/')) return ['client'];
      return ALL_TARGETS;
    case 'app-backend':
    case 'ci-cd':
    case 'deploy-config':
    case 'root-config':
    default:
      return ALL_TARGETS;
  }
}

/**
 * Evaluates a list of changed file paths and decides whether Automation Testing must run.
 * @param {string[]} files
 * @returns {{
 *   runTests: boolean,
 *   triggered: Array<{ path: string, trigger: boolean, category: string }>,
 *   ignored: Array<{ path: string, trigger: boolean, category: string }>,
 *   changedCount: number,
 *   triggerCount: number,
 *   reason: string
 * }}
 */
export function evaluateChangedFiles(files) {
  const uniquePaths = [];
  const seen = new Set();

  for (const raw of files || []) {
    const norm = normalizePath(raw);
    if (!norm || seen.has(norm)) continue;
    seen.add(norm);
    uniquePaths.push(norm);
  }

  const triggered = [];
  const ignored = [];
  const targets = {
    backend: false,
    admin: false,
    staff: false,
    client: false,
  };

  for (const filePath of uniquePaths) {
    const result = classifyFile(filePath);
    if (result.trigger) {
      triggered.push(result);
      for (const t of getImpactedTargets(result)) {
        targets[t] = true;
      }
    } else if (result.category !== 'empty') {
      ignored.push(result);
    }
  }

  const runTests = triggered.length > 0;
  let reason;
  if (uniquePaths.length === 0) {
    reason = 'No changed files detected';
  } else if (runTests) {
    const categories = [...new Set(triggered.map((item) => item.category))].join(', ');
    reason = `Detected ${triggered.length}/${uniquePaths.length} triggering file(s) [${categories}]`;
  } else {
    reason = `All ${uniquePaths.length} changed file(s) are documentation or non-test files`;
  }

  return {
    runTests,
    targets,
    triggered,
    ignored,
    changedCount: uniquePaths.length,
    triggerCount: triggered.length,
    reason,
  };
}

function commitExists(sha, cwd) {
  if (!sha) return false;
  try {
    execFileSync('git', ['cat-file', '-e', `${sha}^{commit}`], { cwd, stdio: 'ignore' });
    return true;
  } catch {
    return false;
  }
}

function runGitDiff(args, cwd) {
  const out = execFileSync(
    'git',
    ['-c', 'core.quotepath=false', 'diff', '--no-renames', '--name-only', '-z', ...args],
    {
      cwd,
      encoding: 'utf8',
      maxBuffer: 50 * 1024 * 1024,
    },
  );
  return out.split('\0').filter((s) => s.length > 0);
}

/**
 * Resolves changed files from Git history according to the GitHub Actions event context.
 * Fails safe (`failSafe: true`) whenever base/head commits cannot be cleanly diffed.
 * @param {object} options
 * @returns {{ failSafe: boolean, files: string[], range: string, reason: string }}
 */
export function getChangedFilesFromGit({
  eventName = '',
  githubSha = '',
  pushBeforeSha = '',
  prBaseSha = '',
  prHeadSha = '',
  mergeGroupBaseSha = '',
  mergeGroupHeadSha = '',
  cwd = process.cwd(),
} = {}) {
  try {
    if (eventName === 'pull_request' || eventName === 'pull_request_target') {
      if (prBaseSha && prHeadSha && commitExists(prBaseSha, cwd) && commitExists(prHeadSha, cwd)) {
        const range = `${prBaseSha}...${prHeadSha}`;
        const files = runGitDiff([range], cwd);
        return { failSafe: false, files, range, reason: `Diffed PR range ${range}` };
      }
      if (commitExists('HEAD^2', cwd) && commitExists('HEAD^1', cwd)) {
        const range = 'HEAD^1..HEAD';
        const files = runGitDiff(['HEAD^1', 'HEAD'], cwd);
        return { failSafe: false, files, range, reason: 'Diffed PR merge commit HEAD^1..HEAD' };
      }
      return {
        failSafe: true,
        files: [],
        range: 'unavailable',
        reason: 'PR base/head commit unavailable; running tests safely',
      };
    }

    if (eventName === 'push') {
      if (!pushBeforeSha || /^0+$/.test(pushBeforeSha)) {
        return {
          failSafe: true,
          files: [],
          range: 'initial-push',
          reason: 'Initial push or new branch; running tests safely',
        };
      }
      if (githubSha && pushBeforeSha === githubSha) {
        return {
          failSafe: false,
          files: [],
          range: `${pushBeforeSha}..${githubSha}`,
          reason: 'No commit delta detected',
        };
      }
      if (!commitExists(pushBeforeSha, cwd) || !commitExists(githubSha || 'HEAD', cwd)) {
        return {
          failSafe: true,
          files: [],
          range: 'unavailable',
          reason: 'Base commit unavailable (e.g. force-push); running tests safely',
        };
      }
      const headRef = githubSha || 'HEAD';
      const range = `${pushBeforeSha}..${headRef}`;
      const files = runGitDiff([pushBeforeSha, headRef], cwd);
      return { failSafe: false, files, range, reason: `Diffed push range ${range}` };
    }

    if (eventName === 'merge_group') {
      if (
        mergeGroupBaseSha &&
        mergeGroupHeadSha &&
        commitExists(mergeGroupBaseSha, cwd) &&
        commitExists(mergeGroupHeadSha, cwd)
      ) {
        const range = `${mergeGroupBaseSha}..${mergeGroupHeadSha}`;
        const files = runGitDiff([mergeGroupBaseSha, mergeGroupHeadSha], cwd);
        return { failSafe: false, files, range, reason: `Diffed merge_group range ${range}` };
      }
      return {
        failSafe: true,
        files: [],
        range: 'unavailable',
        reason: 'Merge group commits unavailable; running tests safely',
      };
    }

    return {
      failSafe: true,
      files: [],
      range: eventName || 'unknown',
      reason: `Event ${eventName || 'unknown'} always triggers tests`,
    };
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err);
    return {
      failSafe: true,
      files: [],
      range: 'git-error',
      reason: `Git diff error (${msg.replace(/[\r\n]+/g, ' ').slice(0, 120)}); running tests safely`,
    };
  }
}

function sanitizeOutputValue(value) {
  return String(value ?? '').replace(/[\r\n]+/g, ' ').trim();
}

function formatPathList(items, limit = 30) {
  if (items.length === 0) return ['_None_'];
  const shown = items.slice(0, limit).map((item) => `- \`${item.path}\` (${item.category})`);
  if (items.length > limit) {
    shown.push(`- _...and ${items.length - limit} more file(s)_`);
  }
  return shown;
}

/**
 * CLI entry point used by GitHub Actions `detect-changes` job.
 * @param {NodeJS.ProcessEnv} env
 * @param {string} cwd
 */
export function runCli(env = process.env, cwd = process.cwd()) {
  const gitResult = getChangedFilesFromGit({
    eventName: env.GITHUB_EVENT_NAME || '',
    githubSha: env.GITHUB_SHA || '',
    pushBeforeSha: env.PUSH_BEFORE_SHA || '',
    prBaseSha: env.PR_BASE_SHA || '',
    prHeadSha: env.PR_HEAD_SHA || '',
    mergeGroupBaseSha: env.MERGE_GROUP_BASE_SHA || '',
    mergeGroupHeadSha: env.MERGE_GROUP_HEAD_SHA || '',
    cwd,
  });

  let evaluation;
  if (gitResult.failSafe) {
    evaluation = {
      runTests: true,
      targets: { backend: true, admin: true, staff: true, client: true },
      triggered: [],
      ignored: [],
      changedCount: 0,
      triggerCount: 0,
      reason: gitResult.reason,
    };
  } else {
    evaluation = evaluateChangedFiles(gitResult.files);
  }

  const outputs = {
    run_tests: evaluation.runTests ? 'true' : 'false',
    run_backend: evaluation.targets.backend ? 'true' : 'false',
    run_admin: evaluation.targets.admin ? 'true' : 'false',
    run_staff: evaluation.targets.staff ? 'true' : 'false',
    run_client: evaluation.targets.client ? 'true' : 'false',
    reason: sanitizeOutputValue(evaluation.reason),
    changed_count: String(evaluation.changedCount),
    trigger_count: String(evaluation.triggerCount),
  };

  if (env.GITHUB_OUTPUT) {
    const lines = Object.entries(outputs).map(([k, v]) => `${k}=${v}`);
    fs.appendFileSync(env.GITHUB_OUTPUT, `${lines.join('\n')}\n`, 'utf8');
  }

  const targetMatrixStr = `backend=${outputs.run_backend}, admin=${outputs.run_admin}, staff=${outputs.run_staff}, client=${outputs.run_client}`;
  const summaryLines = [
    '### Path Filtering Decision',
    `- **Event:** \`${sanitizeOutputValue(env.GITHUB_EVENT_NAME || 'local')}\``,
    `- **Range:** \`${sanitizeOutputValue(gitResult.range)}\``,
    `- **Decision:** \`run_tests=${outputs.run_tests}\``,
    `- **Targets:** ${targetMatrixStr}`,
    `- **Reason:** ${outputs.reason}`,
    '',
  ];

  if (!gitResult.failSafe) {
    summaryLines.push(
      `#### Triggering files (${evaluation.triggered.length})`,
      ...formatPathList(evaluation.triggered, 30),
      '',
      `#### Ignored files (${evaluation.ignored.length})`,
      ...formatPathList(evaluation.ignored, 30),
      '',
    );
  }

  const summaryMd = `${summaryLines.join('\n')}\n`;
  if (env.GITHUB_STEP_SUMMARY) {
    fs.appendFileSync(env.GITHUB_STEP_SUMMARY, summaryMd, 'utf8');
  }

  console.log(
    `[detect-changes] event=${env.GITHUB_EVENT_NAME || 'local'} range=${gitResult.range} run_tests=${outputs.run_tests} targets=(${targetMatrixStr}) changed=${outputs.changed_count} trigger=${outputs.trigger_count} reason="${outputs.reason}"`,
  );

  return { gitResult, evaluation, outputs };
}

const isMain = process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;
if (isMain) {
  runCli();
}
