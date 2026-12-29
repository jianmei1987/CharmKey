import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const DEFAULT_SNAPSHOT_FILE = path.join(__dirname, 'data', 'latest_snapshot.json');
const DEFAULT_RELEASES_DIR = path.join(__dirname, 'releases');

export class SnapshotAndReleaseStore {
  constructor({ snapshotFile = DEFAULT_SNAPSHOT_FILE, releasesDir = DEFAULT_RELEASES_DIR } = {}) {
    this.snapshotFile = snapshotFile;
    this.releasesDir = releasesDir;
    fs.mkdirSync(path.dirname(this.snapshotFile), { recursive: true });
    fs.mkdirSync(this.releasesDir, { recursive: true });
  }

  loadSnapshot() {
    try {
      if (fs.existsSync(this.snapshotFile)) {
        return JSON.parse(fs.readFileSync(this.snapshotFile, 'utf8'));
      }
    } catch {
      // ignore corrupt file
    }
    return null;
  }

  saveSnapshot(snapshot) {
    const payload = {
      ...snapshot,
      updatedAt: snapshot.updatedAt || new Date().toISOString()
    };
    const tmp = `${this.snapshotFile}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(payload, null, 2), 'utf8');
    fs.renameSync(tmp, this.snapshotFile);
    return payload;
  }

  listReleases() {
    fs.mkdirSync(this.releasesDir, { recursive: true });
    const entries = fs.readdirSync(this.releasesDir)
      .filter((name) => name.endsWith('.ipa') || name.endsWith('.zip'))
      .map((name) => {
        const full = path.join(this.releasesDir, name);
        const stat = fs.statSync(full);
        const buf = fs.readFileSync(full);
        const sha256 = crypto.createHash('sha256').update(buf).digest('hex');
        return {
          filename: name,
          kind: name.endsWith('.ipa') ? 'ipa' : 'source_zip',
          sizeBytes: stat.size,
          updatedAt: stat.mtime.toISOString(),
          sha256,
          downloadPath: `./releases/${encodeURIComponent(name)}`
        };
      })
      .sort((a, b) => (b.updatedAt > a.updatedAt ? 1 : -1));

    const latestIpa = entries.find((e) => e.kind === 'ipa') || null;
    const latestSource = entries.find((e) => e.kind === 'source_zip') || null;
    return { latestIpa, latestSource, files: entries };
  }

  saveReleaseBinary(filename, buffer) {
    const safeName = path.basename(filename).replace(/[^a-zA-Z0-9._-]/g, '_');
    if (!safeName.endsWith('.ipa') && !safeName.endsWith('.zip')) {
      throw new Error('Only .ipa or .zip release artifacts are allowed');
    }
    fs.mkdirSync(this.releasesDir, { recursive: true });
    const target = path.join(this.releasesDir, safeName);
    fs.writeFileSync(target, buffer);
    return this.listReleases();
  }

  resolveReleaseFile(filename) {
    const safeName = path.basename(filename);
    const full = path.resolve(this.releasesDir, safeName);
    if (!full.startsWith(path.resolve(this.releasesDir))) return null;
    if (!fs.existsSync(full) || fs.statSync(full).isDirectory()) return null;
    return full;
  }
}
