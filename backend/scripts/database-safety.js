const OVERRIDE_FLAG = '--i-know-this-is-not-production';

function databaseName(uri) {
  if (typeof uri !== 'string' || !uri.trim()) return '';
  try {
    return decodeURIComponent(new URL(uri).pathname.replace(/^\//, '').split('/')[0] || '');
  } catch (_) {
    return '';
  }
}

function assertSafeDatabaseUri(uri, allowOverride = false) {
  const name = databaseName(uri);
  if (allowOverride || /_(dev|test)$/i.test(name)) return name;
  const error = new Error(
    `Refusing to run against database "${name || '(unspecified)'}". Use a database ending in _dev or _test, or pass ${OVERRIDE_FLAG}.`,
  );
  error.code = 'UNSAFE_DATABASE';
  throw error;
}

module.exports = { OVERRIDE_FLAG, databaseName, assertSafeDatabaseUri };
