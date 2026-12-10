import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const rootDir = path.resolve(__dirname, '..');
const pkgPath = path.join(rootDir, 'package.json');
const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));

const scripts = pkg.scripts ?? {};
const testDescriptions = pkg.testDescriptions ?? {};

const scriptDescriptions = {
  help: 'Hien thi danh sach va mo ta toan bo cac lenh npm trong SmartSpace monorepo.',

  'backend:dev': 'Khoi chay Spring Boot Backend o che do dev ket noi MySQL Cloud (TiDB).',
  'backend:dev:local': 'Khoi chay Spring Boot Backend o che do dev ket noi MySQL Local (khong dung TiDB Cloud).',
  'client:dev': 'Cap nhat LAN IP (update_ip.ps1) va chay app Client tren cong 9090.',
  'client-web:dev': 'Chay truc tiep app Web Client tren Chrome cong 9090 (khong chay update_ip.ps1).',
  'admin:dev': 'Cap nhat LAN IP (update_ip.ps1) va chay app Admin tren cong 9090.',
  'admin-web:dev': 'Chay truc tiep app Web Admin tren Chrome cong 9090 (khong chay update_ip.ps1).',
  'staff:dev': 'Cap nhat LAN IP (update_ip.ps1) va chay app Staff tren cong 9090.',
  'staff-web:dev': 'Chay truc tiep app Web Staff tren Chrome cong 9090 (khong chay update_ip.ps1).',

  'backend:coverage': 'Chay Unit test Backend va xuat bao cao JaCoCo coverage (loai tru integration & app context).',
  'client:coverage': 'Chay Flutter test va xuat file coverage cho smartspace_client.',
  'admin:coverage': 'Chay Flutter test va xuat file coverage cho smartspace_admin.',
  'staff:coverage': 'Chay Flutter test va xuat file coverage cho smartspace_staff.',
  'shared:coverage': 'Chay Flutter test va xuat file coverage cho mobile_shared.',

  'perf:bench': 'Chay k6/Node performance benchmark cho Backend API (performance/run-perf-benchmark.mjs).',

  'backend:build': 'Dong goi file JAR SmartSpace_Backend bang Maven (clean package -DskipTests).',
  'client:build': 'Cap nhat LAN IP, hoi chon backend (Local/AWS EC2) va build APK Release cho smartspace_client.',
  'admin:build': 'Cap nhat LAN IP, hoi chon backend (Local/AWS EC2) va build APK Release cho smartspace_admin.',
  'staff:build': 'Cap nhat LAN IP, hoi chon backend (Local/AWS EC2) va build APK Release cho smartspace_staff.',
  'build:release': 'Cap nhat LAN IP, hoi chon backend Local ([IP_LAN]:[PORT]) hoac AWS EC2 (https://smartspace-project.duckdns.org/) va build APK Release cho ca 3 app Flutter.',

  'client:build:debug': 'Cap nhat LAN IP va build APK Debug cho smartspace_client (buildApkDebug.ps1).',
  'admin:build:debug': 'Cap nhat LAN IP va build APK Debug cho smartspace_admin (buildApkDebug.ps1).',
  'staff:build:debug': 'Cap nhat LAN IP va build APK Debug cho smartspace_staff (buildApkDebug.ps1).',
  'build:debug': 'Cap nhat LAN IP va build APK Debug cho ca 3 app Flutter (client, admin, staff).',

  'client:install': 'Cai dat APK Release cua smartspace_client len thiet bi Android qua ADB.',
  'admin:install': 'Cai dat APK Release cua smartspace_admin len thiet bi Android qua ADB.',
  'staff:install': 'Cai dat APK Release cua smartspace_staff len thiet bi Android qua ADB.',
  'install:release': 'Cai dat APK Release cua ca 3 app Flutter len thiet bi Android qua ADB.',

  'client:install:debug': 'Cai dat APK Debug cua smartspace_client len thiet bi Android qua ADB.',
  'admin:install:debug': 'Cai dat APK Debug cua smartspace_admin len thiet bi Android qua ADB.',
  'staff:install:debug': 'Cai dat APK Debug cua smartspace_staff len thiet bi Android qua ADB.',
  'install:debug': 'Cai dat APK Debug cua ca 3 app Flutter len thiet bi Android qua ADB.',

  'client:analyze': 'Kiem tra tinh trang static code (flutter analyze) cho smartspace_client.',
  'admin:analyze': 'Kiem tra tinh trang static code (flutter analyze) cho smartspace_admin.',
  'staff:analyze': 'Kiem tra tinh trang static code (flutter analyze) cho smartspace_staff.',
  'analyze:all': 'Chay flutter analyze lan luot cho client, admin, staff va mobile_shared.',

  'flutter:get': 'Chay flutter pub get cho tat ca 4 package Flutter (admin, client, staff, mobile_shared).',
  'flutter:clean': 'Chay flutter clean cho tat ca 4 package Flutter (admin, client, staff, mobile_shared).',
};

const customCommandLabels = {
  'test:smp': 'npm run test:smp -- SMP-XXX',
};

const sections = [
  {
    title: 'General',
    keys: ['help'],
  },
  {
    title: 'Development',
    keys: [
      'backend:dev',
      'backend:dev:local',
      'client:dev',
      'client-web:dev',
      'admin:dev',
      'admin-web:dev',
      'staff:dev',
      'staff-web:dev',
    ],
  },
  {
    title: 'Full Automation (Playwright + Native)',
    keys: ['test:full'],
  },
  {
    title: 'Playwright Testing (E2E / API)',
    keys: [
      'backend:test',
      'admin:test',
      'staff:test',
      'client:test',
      'test:all',
      'test:smp',
    ],
  },
  {
    title: 'Native Testing (JUnit / Flutter Test)',
    keys: [
      'backend:test:native',
      'backend:test:integration',
      'backend:test:app',
      'client:test:native',
      'admin:test:native',
      'staff:test:native',
      'shared:test:native',
    ],
  },
  {
    title: 'Code Coverage',
    keys: [
      'backend:coverage',
      'client:coverage',
      'admin:coverage',
      'staff:coverage',
      'shared:coverage',
    ],
  },
  {
    title: 'Performance Benchmark',
    keys: ['perf:bench'],
  },
  {
    title: 'Build (Backend & APK Release / Debug)',
    keys: [
      'backend:build',
      'client:build',
      'admin:build',
      'staff:build',
      'build:release',
      'client:build:debug',
      'admin:build:debug',
      'staff:build:debug',
      'build:debug',
    ],
  },
  {
    title: 'Install APK (ADB Release / Debug)',
    keys: [
      'client:install',
      'admin:install',
      'staff:install',
      'install:release',
      'client:install:debug',
      'admin:install:debug',
      'staff:install:debug',
      'install:debug',
    ],
  },
  {
    title: 'Static Analysis (Flutter Analyze)',
    keys: [
      'client:analyze',
      'admin:analyze',
      'staff:analyze',
      'analyze:all',
    ],
  },
  {
    title: 'Flutter Maintenance',
    keys: ['flutter:get', 'flutter:clean'],
  },
];

const documentedKeys = new Set();
const renderedSections = [];

for (const section of sections) {
  const items = [];
  for (const key of section.keys) {
    if (!Object.hasOwn(scripts, key)) continue;
    documentedKeys.add(key);
    items.push({
      key,
      label: customCommandLabels[key] ?? `npm run ${key}`,
      desc: testDescriptions[key] ?? scriptDescriptions[key] ?? scripts[key],
    });
  }
  if (items.length > 0) {
    renderedSections.push({ title: section.title, items });
  }
}

const uncategorizedKeys = Object.keys(scripts).filter(
  (key) => !documentedKeys.has(key),
);
if (uncategorizedKeys.length > 0) {
  renderedSections.push({
    title: 'Other Scripts',
    items: uncategorizedKeys.map((key) => ({
      key,
      label: customCommandLabels[key] ?? `npm run ${key}`,
      desc: testDescriptions[key] ?? scriptDescriptions[key] ?? scripts[key],
    })),
  });
}

const maxLabelLen = renderedSections
  .flatMap((s) => s.items)
  .reduce((max, item) => Math.max(max, item.label.length), 0);

const lines = [
  'SmartSpace Development Commands',
  `Total scripts: ${Object.keys(scripts).length}`,
];

for (const section of renderedSections) {
  lines.push('');
  lines.push(`${section.title}:`);
  for (const item of section.items) {
    lines.push(`  ${item.label.padEnd(maxLabelLen)}  - ${item.desc}`);
  }
}

console.log(lines.join('\n'));
