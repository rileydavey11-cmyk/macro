import { registerHooks } from 'node:module';

// Vite's native dependencies may inspect the container's /usr/bin/ldd.
// A Nix Node process needs bindings for the libc that it actually loaded.
const report = process.platform === 'linux' && process.report.getReport();
export const usesGlibc = Boolean(report && (
  report.header.glibcVersionRuntime ||
  report.sharedObjects.some(path => /\/ld-linux[^/]*\.so\.\d+$/.test(path))
));

if (usesGlibc) {
  const bindings = new Map();
  for (const name of ['@rolldown/binding', '@tailwindcss/oxide', 'lightningcss']) {
    const base = `${name}-linux-${process.arch}`;
    for (const suffix of ['', '/package.json']) {
      bindings.set(`${base}-musl${suffix}`, `${base}-gnu${suffix}`);
    }
  }

  registerHooks({
    resolve(specifier, context, nextResolve) {
      return nextResolve(bindings.get(specifier) ?? specifier, context);
    },
  });
}
