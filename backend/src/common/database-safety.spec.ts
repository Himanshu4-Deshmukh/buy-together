const { assertSafeDatabaseUri, databaseName, OVERRIDE_FLAG } = require('../../scripts/database-safety');

describe('database safety guard', () => {
  it('accepts only _dev and _test database names by default', () => {
    expect(databaseName('mongodb://user:pass@localhost:27017/shop_dev?authSource=admin')).toBe('shop_dev');
    expect(assertSafeDatabaseUri('mongodb://localhost:27017/shop_test')).toBe('shop_test');
    expect(() => assertSafeDatabaseUri('mongodb://localhost:27017/shop')).toThrow('shop');
  });

  it('requires and accepts the explicit override for other names', () => {
    expect(assertSafeDatabaseUri('mongodb://localhost:27017/shop_prod', true)).toBe('shop_prod');
    expect(OVERRIDE_FLAG).toBe('--i-know-this-is-not-production');
  });

  it('refusal errors include the database name but never URI credentials', () => {
    const uri = 'mongodb://private-user:private-password@localhost:27017/shop_prod';
    try {
      assertSafeDatabaseUri(uri);
      fail('Expected unsafe database URI to be rejected');
    } catch (error) {
      expect(error.message).toContain('shop_prod');
      expect(error.message).not.toContain('private-user');
      expect(error.message).not.toContain('private-password');
      expect(error.message).not.toContain('mongodb://');
    }
  });
});
