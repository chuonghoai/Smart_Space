import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { after, describe, it } from 'node:test';
import { classifyFile, evaluateChangedFiles, getChangedFilesFromGit, runCli } from './detect-changes.mjs';

const REPO_ROOT = path.resolve(import.meta.dirname, '..', '..');
const SUMMARIZE_CI_PATH = path.join(REPO_ROOT, 'playwright', 'scripts', 'summarize-ci.mjs');

const tempDirs = [];

function makeTempDir(prefix) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), prefix));
  tempDirs.push(dir);
  return dir;
}

function git(cwd, ...args) {
  return execFileSync('git', args, { cwd, encoding: 'utf8' }).trim();
}

function writeAndStage(repoDir, relPath, content) {
  const fullPath = path.join(repoDir, relPath);
  fs.mkdirSync(path.dirname(fullPath), { recursive: true });
  fs.writeFileSync(fullPath, content, 'utf8');
  git(repoDir, 'add', relPath);
}

function commitFile(repoDir, relPath, content, message) {
  writeAndStage(repoDir, relPath, content);
  git(repoDir, 'commit', '-m', message);
  return git(repoDir, 'rev-parse', 'HEAD');
}

function createSeededGitRepo() {
  const repoDir = makeTempDir('smartspace-ci-filter-');
  git(repoDir, 'init', '-b', 'dev');
  git(repoDir, 'config', 'user.name', 'CI Test Bot');
  git(repoDir, 'config', 'user.email', 'ci-bot@smartspace.local');

  writeAndStage(repoDir, 'README.md', '# SmartSpace\n');
  writeAndStage(repoDir, 'docs/guide.md', '# Guide\n');
  writeAndStage(repoDir, 'docs/obsolete.md', '# Obsolete\n');
  writeAndStage(repoDir, 'SmartSpace_Backend/Foo.java', 'class Foo {}\n');
  writeAndStage(repoDir, 'SmartSpace_Backend/pom.xml', '<project/>\n');
  writeAndStage(repoDir, 'smartspace_client/lib/a.dart', 'void main() {}\n');
  writeAndStage(repoDir, 'smartspace_staff/lib/a.dart', 'void main() {}\n');
  writeAndStage(repoDir, 'mobile_shared/lib/old.dart', 'class Old {}\n');
  git(repoDir, 'commit', '-m', 'chore: initial seed');
  return repoDir;
}

after(() => {
  for (const dir of tempDirs) {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

describe('Phase 3 - 14 Mandatory Scenarios & Repository-Specific Rules', () => {
  const scenarios = [
    {
      id: 1,
      name: 'Chỉ thay đổi .agents/** (bao gồm .md, .json, .yaml, .toml, .mjs)',
      files: [
        '.agents/README.md',
        '.agents/rules/shared-workflow.md',
        '.agents/skills/design-taste-frontend/evals/evals.json',
        '.agents/skills/impeccable/agents/openai.yaml',
        '.agents/skills/impeccable/agents/impeccable_documenter.toml',
        '.agents/skills/design-taste-frontend/scripts/lint.mjs',
      ],
      expectedRun: false,
    },
    {
      id: 2,
      name: 'Chỉ thay đổi docs/** (bao gồm .md, .png, .pdf, .drawio, .sql)',
      files: [
        'docs/TestCaseList.md',
        'docs/TestCases/SMP-001.md',
        'docs/diagrams/architecture.drawio',
        'docs/images/screen.png',
        'docs/manual.pdf',
      ],
      expectedRun: false,
    },
    {
      id: 3,
      name: 'Chỉ thay đổi architecture/**, app_architecture/**, backend_architecture/**',
      files: [
        'architecture/overview.md',
        'app_architecture/architecture/ui.md',
        'backend_architecture/api_rules.md',
      ],
      expectedRun: false,
    },
    {
      id: 4,
      name: 'Chỉ thay đổi README.md và các file markdown/license ở root',
      files: [
        'README.md',
        'CLAUDE.md',
        'DESIGN.md',
        'PRODUCT.md',
        'backlog.md',
        'CHANGELOG.md',
        'CONTRIBUTING.md',
        'LICENSE',
      ],
      expectedRun: false,
    },
    {
      id: 5,
      name: 'Thay đổi smartspace_client/**',
      files: ['smartspace_client/lib/main.dart'],
      expectedRun: true,
    },
    {
      id: 6,
      name: 'Thay đổi smartspace_admin/**',
      files: ['smartspace_admin/lib/features/dashboard/page.dart'],
      expectedRun: true,
    },
    {
      id: 7,
      name: 'Thay đổi smartspace_staff/**',
      files: ['smartspace_staff/pubspec.yaml'],
      expectedRun: true,
    },
    {
      id: 8,
      name: 'Thay đổi mobile_shared/**',
      files: ['mobile_shared/lib/core/theme/app_colors.dart'],
      expectedRun: true,
    },
    {
      id: 9,
      name: 'Thay đổi SmartSpace_Backend/** (tên thư mục thực tế trong repo)',
      files: ['SmartSpace_Backend/src/main/java/com/vn/smart_space/SmartSpaceApplication.java'],
      expectedRun: true,
    },
    {
      id: 10,
      name: 'Thay đổi package.json tại root',
      files: ['package.json'],
      expectedRun: true,
    },
    {
      id: 11,
      name: 'Thay đổi docker-compose.yml tại root',
      files: ['docker-compose.yml'],
      expectedRun: true,
    },
    {
      id: 12,
      name: 'Thay đổi .github/workflows/**',
      files: ['.github/workflows/playwright-automation.yml'],
      expectedRun: true,
    },
    {
      id: 13,
      name: 'Thay đổi đồng thời docs và code',
      files: ['docs/TestCaseList.md', 'README.md', 'smartspace_admin/lib/main.dart'],
      expectedRun: true,
    },
    {
      id: 14,
      name: 'Chỉ thay đổi nhiều file tài liệu cùng lúc',
      files: [
        'docs/TestCaseList.md',
        'docs/deploy-aws.md',
        '.agents/rules/shared-git-rules.md',
        '.taste-skill/app/direction.json',
        '.vscode/settings.json',
        'architecture/flow.drawio',
        'app_architecture/README.md',
        'backend_architecture/workflow.md',
        'weekly_reports/BaoCaoTuan14/BaoCaoTuan14.md',
        'backups/db_migration_20261202_164955/local_smart_space_backup.sql',
        'README.md',
        'SmartSpace_Backend/README.md',
        'smartspace_client/setting.md',
        'mobile_shared/assets/audio/LICENSE-AUDIO.md',
      ],
      expectedRun: false,
    },
  ];

  for (const sc of scenarios) {
    it(`Scenario ${sc.id}: ${sc.name} -> ${sc.expectedRun ? 'Run' : 'Skip'}`, () => {
      const res = evaluateChangedFiles(sc.files);
      assert.equal(res.runTests, sc.expectedRun);
    });
  }

  it('Repository-specific config, script & deploy triggers work accurately', () => {
    const mustTrigger = [
      '.github/scripts/detect-changes.mjs',
      '.github/README.md', // CI/CD directory always triggers
      'playwright/backend/auth-api.spec.ts',
      'playwright/scripts/summarize-ci.mjs',
      'playwright.config.ts',
      'tsconfig.json',
      'package-lock.json',
      'docker-compose.yaml',
      'docker-compose.coturn.yml',
      'deploy/docker-compose.prod.yml',
      'deploy/Caddyfile',
      'runAllTests.ps1',
      'testapi.ps1',
      'Makefile',
      'Dockerfile',
      'vitest.config.ts',
      'nginx.conf',
      'pyproject.toml',
      'settings.gradle.kts',
      'SmartSpace_Backend/pom.xml',
      'smartspace_client/l10n.yaml',
      'smartspace_admin/android/app/build.gradle.kts',
    ];
    for (const file of mustTrigger) {
      assert.equal(classifyFile(file).trigger, true, `Expected trigger=true for ${file}`);
    }

    const mustSkip = [
      '.ai/notes.txt',
      '.gitignore',
      'docs/images/logo.png',
      'notes.md',
      'SmartSpace_Backend/README.md',
      'smartspace_admin/ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md',
      'mobile_shared/CHANGELOG.md',
      'buildApkRelease.ps1',
      'buildApkDebug.ps1',
      'installApkRelease.ps1',
      'installApkDebug.ps1',
      'update_ip.ps1',
      'scripts/help.mjs',
    ];
    for (const file of mustSkip) {
      assert.equal(classifyFile(file).trigger, false, `Expected trigger=false for ${file}`);
    }
  });
});

describe('Real Git Repository Integration (PR, Push, Rename, Delete, Unicode, Fail-Safe)', () => {
  it('Handles multi-commit pull_request: docs-only -> Skip; docs + code -> Run', () => {
    const repo = createSeededGitRepo();
    const baseSha = git(repo, 'rev-parse', 'HEAD');

    git(repo, 'checkout', '-b', 'feat/docs-and-code');
    commitFile(repo, 'docs/a.md', '# A\n', 'docs: add a');
    commitFile(repo, 'docs/Báo cáo.md', '# Báo cáo\n', 'docs: add vietnamese filename');
    const docsHeadSha = commitFile(repo, '.agents/README.md', '# Agents\n', 'docs: update agents');

    const prDocsOnly = getChangedFilesFromGit({
      eventName: 'pull_request',
      prBaseSha: baseSha,
      prHeadSha: docsHeadSha,
      cwd: repo,
    });
    assert.equal(prDocsOnly.failSafe, false);
    assert.equal(evaluateChangedFiles(prDocsOnly.files).runTests, false);

    // PR updated with additional code commit (pull_request synchronize)
    const codeHeadSha = commitFile(repo, 'SmartSpace_Backend/pom.xml', '<project><v>2</v></project>\n', 'build: update pom');
    const prSyncWithCode = getChangedFilesFromGit({
      eventName: 'pull_request',
      prBaseSha: baseSha,
      prHeadSha: codeHeadSha,
      cwd: repo,
    });
    assert.equal(prSyncWithCode.failSafe, false);
    assert.equal(evaluateChangedFiles(prSyncWithCode.files).runTests, true);

    // Another docs commit pushed after code commit -> PR still runs tests!
    const finalHeadSha = commitFile(repo, 'README.md', '# Updated README\n', 'docs: readme');
    const prSyncAfterDocs = getChangedFilesFromGit({
      eventName: 'pull_request',
      prBaseSha: baseSha,
      prHeadSha: finalHeadSha,
      cwd: repo,
    });
    assert.equal(prSyncAfterDocs.failSafe, false);
    assert.equal(evaluateChangedFiles(prSyncAfterDocs.files).runTests, true);
  });

  it('Handles direct push commits (doc-only -> Skip, mixed -> Run, initial push & missing SHA -> Fail-Safe Run)', () => {
    const repo = createSeededGitRepo();
    const sha0 = git(repo, 'rev-parse', 'HEAD');

    const sha1 = commitFile(repo, 'docs/guide.md', '# Updated Guide\n', 'docs: update guide');
    const pushDoc = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: sha0,
      githubSha: sha1,
      cwd: repo,
    });
    assert.equal(pushDoc.failSafe, false);
    assert.equal(evaluateChangedFiles(pushDoc.files).runTests, false);

    writeAndStage(repo, 'docs/img.png', 'png-bytes');
    writeAndStage(repo, 'smartspace_client/lib/a.dart', 'void main() { print(1); }\n');
    git(repo, 'commit', '-m', 'feat: mixed docs and client');
    const sha2 = git(repo, 'rev-parse', 'HEAD');

    const pushMixed = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: sha1,
      githubSha: sha2,
      cwd: repo,
    });
    assert.equal(pushMixed.failSafe, false);
    assert.equal(evaluateChangedFiles(pushMixed.files).runTests, true);

    // Initial push (all zeros before SHA) -> fail-safe Run
    const pushInitial = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: '0000000000000000000000000000000000000000',
      githubSha: sha2,
      cwd: repo,
    });
    assert.equal(pushInitial.failSafe, true);

    // Force-push / missing base SHA -> fail-safe Run
    const pushMissing = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef',
      githubSha: sha2,
      cwd: repo,
    });
    assert.equal(pushMissing.failSafe, true);
  });

  it('Handles file renames (code->docs triggers Run; docs->docs Skips) and file deletes', () => {
    const repo = createSeededGitRepo();

    // Rename code -> docs: MUST trigger tests because backend source was removed
    const beforeRename1 = git(repo, 'rev-parse', 'HEAD');
    git(repo, 'mv', 'SmartSpace_Backend/Foo.java', 'docs/Foo.md');
    git(repo, 'commit', '-m', 'refactor: move Foo.java to docs');
    const afterRename1 = git(repo, 'rev-parse', 'HEAD');
    const diffRenameCodeToDoc = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: beforeRename1,
      githubSha: afterRename1,
      cwd: repo,
    });
    assert.equal(evaluateChangedFiles(diffRenameCodeToDoc.files).runTests, true);

    // Rename docs -> docs: Skip
    const beforeRename2 = afterRename1;
    git(repo, 'mv', 'docs/guide.md', 'docs/guide-v2.md');
    git(repo, 'commit', '-m', 'docs: rename guide');
    const afterRename2 = git(repo, 'rev-parse', 'HEAD');
    const diffRenameDocToDoc = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: beforeRename2,
      githubSha: afterRename2,
      cwd: repo,
    });
    assert.equal(evaluateChangedFiles(diffRenameDocToDoc.files).runTests, false);

    // Rename staff -> staff: Run
    const beforeRename3 = afterRename2;
    git(repo, 'mv', 'smartspace_staff/lib/a.dart', 'smartspace_staff/lib/b.dart');
    git(repo, 'commit', '-m', 'refactor: rename staff file');
    const afterRename3 = git(repo, 'rev-parse', 'HEAD');
    const diffRenameStaff = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: beforeRename3,
      githubSha: afterRename3,
      cwd: repo,
    });
    assert.equal(evaluateChangedFiles(diffRenameStaff.files).runTests, true);

    // Delete doc file: Skip
    const beforeDelDoc = afterRename3;
    git(repo, 'rm', 'docs/obsolete.md');
    git(repo, 'commit', '-m', 'docs: remove obsolete doc');
    const afterDelDoc = git(repo, 'rev-parse', 'HEAD');
    const diffDelDoc = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: beforeDelDoc,
      githubSha: afterDelDoc,
      cwd: repo,
    });
    assert.equal(evaluateChangedFiles(diffDelDoc.files).runTests, false);

    // Delete mobile_shared file: Run
    const beforeDelCode = afterDelDoc;
    git(repo, 'rm', 'mobile_shared/lib/old.dart');
    git(repo, 'commit', '-m', 'chore: remove unused shared dart file');
    const afterDelCode = git(repo, 'rev-parse', 'HEAD');
    const diffDelCode = getChangedFilesFromGit({
      eventName: 'push',
      pushBeforeSha: beforeDelCode,
      githubSha: afterDelCode,
      cwd: repo,
    });
    assert.equal(evaluateChangedFiles(diffDelCode.files).runTests, true);
  });

  it('runCli writes GITHUB_OUTPUT and GITHUB_STEP_SUMMARY cleanly', () => {
    const repo = createSeededGitRepo();
    const before = git(repo, 'rev-parse', 'HEAD');
    const afterSha = commitFile(repo, 'docs/notes.md', '# Notes\n', 'docs: notes');

    const ioDir = makeTempDir('smartspace-gh-io-');
    const outPath = path.join(ioDir, 'output.txt');
    const sumPath = path.join(ioDir, 'summary.md');
    fs.writeFileSync(outPath, '', 'utf8');
    fs.writeFileSync(sumPath, '', 'utf8');

    const res = runCli(
      {
        GITHUB_EVENT_NAME: 'push',
        PUSH_BEFORE_SHA: before,
        GITHUB_SHA: afterSha,
        GITHUB_OUTPUT: outPath,
        GITHUB_STEP_SUMMARY: sumPath,
      },
      repo,
    );

    assert.equal(res.outputs.run_tests, 'false');
    assert.equal(res.outputs.run_backend, 'false');
    assert.equal(res.outputs.run_admin, 'false');
    assert.equal(res.outputs.run_staff, 'false');
    assert.equal(res.outputs.run_client, 'false');
    const outText = fs.readFileSync(outPath, 'utf8');
    assert.match(outText, /^run_tests=false$/m);
    assert.match(outText, /^run_backend=false$/m);
    const sumText = fs.readFileSync(sumPath, 'utf8');
    assert.match(sumText, /run_tests=false/);
  });

  it('Per-service target matrix routes changes accurately and fail-safe enables all 4 targets', () => {
    assert.deepEqual(
      evaluateChangedFiles(['smartspace_admin/lib/main.dart', 'playwright/admin/admin-web.spec.ts']).targets,
      { backend: false, admin: true, staff: false, client: false },
    );
    assert.deepEqual(
      evaluateChangedFiles(['smartspace_staff/lib/main.dart', 'playwright/staff/staff-web.spec.ts']).targets,
      { backend: false, admin: false, staff: true, client: false },
    );
    assert.deepEqual(
      evaluateChangedFiles(['smartspace_client/lib/main.dart', 'playwright/client/client-web.spec.ts']).targets,
      { backend: false, admin: false, staff: false, client: true },
    );
    assert.deepEqual(
      evaluateChangedFiles(['mobile_shared/lib/core/theme/app_colors.dart']).targets,
      { backend: false, admin: true, staff: true, client: true },
    );
    assert.deepEqual(
      evaluateChangedFiles(['playwright/backend/auth-api.spec.ts']).targets,
      { backend: true, admin: false, staff: false, client: false },
    );
    assert.deepEqual(
      evaluateChangedFiles(['SmartSpace_Backend/src/main/java/com/vn/smart_space/SmartSpaceApplication.java']).targets,
      { backend: true, admin: true, staff: true, client: true },
    );
    assert.deepEqual(
      evaluateChangedFiles(['.github/workflows/playwright-automation.yml']).targets,
      { backend: true, admin: true, staff: true, client: true },
    );
    assert.deepEqual(
      evaluateChangedFiles(['package.json']).targets,
      { backend: true, admin: true, staff: true, client: true },
    );
    assert.deepEqual(
      evaluateChangedFiles(['playwright/helpers/service-manager.mjs']).targets,
      { backend: true, admin: true, staff: true, client: true },
    );

    const repo = createSeededGitRepo();
    const headSha = git(repo, 'rev-parse', 'HEAD');
    const ioDir = makeTempDir('smartspace-gh-failsafe-');
    const outPath = path.join(ioDir, 'output.txt');
    const sumPath = path.join(ioDir, 'summary.md');
    fs.writeFileSync(outPath, '', 'utf8');
    fs.writeFileSync(sumPath, '', 'utf8');

    const failSafeRes = runCli(
      {
        GITHUB_EVENT_NAME: 'push',
        PUSH_BEFORE_SHA: '0000000000000000000000000000000000000000',
        GITHUB_SHA: headSha,
        GITHUB_OUTPUT: outPath,
        GITHUB_STEP_SUMMARY: sumPath,
      },
      repo,
    );
    assert.equal(failSafeRes.outputs.run_tests, 'true');
    assert.equal(failSafeRes.outputs.run_backend, 'true');
    assert.equal(failSafeRes.outputs.run_admin, 'true');
    assert.equal(failSafeRes.outputs.run_staff, 'true');
    assert.equal(failSafeRes.outputs.run_client, 'true');
  });
});

describe('summarize-ci.mjs Skipped & Failure Status Handling', () => {
  function runSummarize(extraEnv) {
    const dir = makeTempDir('smartspace-sum-');
    const artifactsDir = path.join(dir, 'artifacts');
    const summaryFile = path.join(dir, 'step-summary.md');
    fs.mkdirSync(artifactsDir, { recursive: true });
    fs.writeFileSync(summaryFile, '', 'utf8');

    const proc = spawnSync(process.execPath, [SUMMARIZE_CI_PATH, artifactsDir], {
      env: {
        ...process.env,
        GITHUB_STEP_SUMMARY: summaryFile,
        ...extraEnv,
      },
      encoding: 'utf8',
    });

    return {
      status: proc.status,
      stdout: proc.stdout,
      stderr: proc.stderr,
      summary: fs.readFileSync(summaryFile, 'utf8'),
    };
  }

  it('Exits 0 when detect-changes succeeds with run_tests=false and all 4 test jobs are skipped', () => {
    const res = runSummarize({
      RES_DETECT_CHANGES: 'success',
      RUN_TESTS: 'false',
      FILTER_REASON: 'All 2 changed file(s) are documentation or non-test files',
      RES_BACKEND: 'skipped',
      RES_ADMIN: 'skipped',
      RES_STAFF: 'skipped',
      RES_CLIENT: 'skipped',
    });
    assert.equal(res.status, 0);
    assert.match(res.summary, /bỏ qua chủ động \(skipped\)/);
  });

  it('Exits 1 when run_tests=true and a test job fails', () => {
    const res = runSummarize({
      RES_DETECT_CHANGES: 'success',
      RUN_TESTS: 'true',
      RES_BACKEND: 'failure',
      RES_ADMIN: 'success',
      RES_STAFF: 'success',
      RES_CLIENT: 'success',
    });
    assert.equal(res.status, 1);
  });

  it('Exits 1 when run_tests=true and a test job is unexpectedly skipped', () => {
    const res = runSummarize({
      RES_DETECT_CHANGES: 'success',
      RUN_TESTS: 'true',
      RES_BACKEND: 'success',
      RES_ADMIN: 'skipped',
      RES_STAFF: 'success',
      RES_CLIENT: 'success',
    });
    assert.equal(res.status, 1);
  });

  it('Exits 1 when detect-changes itself fails', () => {
    const res = runSummarize({
      RES_DETECT_CHANGES: 'failure',
      RUN_TESTS: '',
      RES_BACKEND: 'skipped',
      RES_ADMIN: 'skipped',
      RES_STAFF: 'skipped',
      RES_CLIENT: 'skipped',
    });
    assert.equal(res.status, 1);
    assert.match(res.summary, /Lỗi Path Filtering/);
  });

  it('Exits 0 on selective run when filtered jobs are skipped intentionally', () => {
    const res = runSummarize({
      RES_DETECT_CHANGES: 'success',
      RES_BUILD_BACKEND: 'success',
      RUN_TESTS: 'true',
      RUN_BACKEND: 'false',
      RUN_ADMIN: 'true',
      RUN_STAFF: 'false',
      RUN_CLIENT: 'false',
      RES_BACKEND: 'skipped',
      RES_ADMIN: 'success',
      RES_STAFF: 'skipped',
      RES_CLIENT: 'skipped',
    });
    assert.equal(res.status, 0);
    assert.match(res.summary, /skipped \(filtered\)/);
  });

  it('Exits 1 when build-backend fails while run_tests=true', () => {
    const res = runSummarize({
      RES_DETECT_CHANGES: 'success',
      RES_BUILD_BACKEND: 'failure',
      RUN_TESTS: 'true',
      RUN_BACKEND: 'true',
      RUN_ADMIN: 'true',
      RUN_STAFF: 'true',
      RUN_CLIENT: 'true',
      RES_BACKEND: 'skipped',
      RES_ADMIN: 'skipped',
      RES_STAFF: 'skipped',
      RES_CLIENT: 'skipped',
    });
    assert.equal(res.status, 1);
    assert.match(res.summary, /Lỗi Build Backend JAR/);
  });

  it('Reports Playwright flaky tests separately from pass count', () => {
    const dir = makeTempDir('smartspace-sum-flaky-');
    const artifactsDir = path.join(dir, 'artifacts');
    const backendReportDir = path.join(artifactsDir, 'backend');
    const summaryFile = path.join(dir, 'step-summary.md');
    fs.mkdirSync(backendReportDir, { recursive: true });
    fs.writeFileSync(summaryFile, '', 'utf8');
    fs.writeFileSync(
      path.join(backendReportDir, 'results.json'),
      JSON.stringify({ stats: { expected: 3, flaky: 1, unexpected: 0, skipped: 0 } }),
      'utf8',
    );

    const proc = spawnSync(process.execPath, [SUMMARIZE_CI_PATH, artifactsDir], {
      env: {
        ...process.env,
        GITHUB_STEP_SUMMARY: summaryFile,
        RES_DETECT_CHANGES: 'success',
        RES_BUILD_BACKEND: 'success',
        RUN_TESTS: 'true',
        RUN_BACKEND: 'true',
        RUN_ADMIN: 'false',
        RUN_STAFF: 'false',
        RUN_CLIENT: 'false',
        RES_BACKEND: 'success',
        RES_ADMIN: 'skipped',
        RES_STAFF: 'skipped',
        RES_CLIENT: 'skipped',
      },
      encoding: 'utf8',
    });

    assert.equal(proc.status, 0);
    const summary = fs.readFileSync(summaryFile, 'utf8');
    assert.match(summary, /\| Backend \| success \| 4 \| 3 \| 1 \| 0 \| 0 \|/);
    assert.match(summary, /PASS=3, FLAKY=1, FAIL=0, SKIPPED=0/);
  });
});
