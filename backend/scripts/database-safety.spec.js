const { assertSafeDatabaseUri, databaseName } = require('./database-safety');

describe('database safety guard', () => {
  it('reads the database name without exposing URI credentials', () => {
    const uri = 'mongodb://private-user:private-password@localhost:27017/shop_dev?authSource=admin';
    expect(databaseName(uri)).toBe('shop_dev');
    let message = '';
    try {
      assertSafeDatabaseUri(uri.replace('shop_dev', 'shop_prod'));
    } catch (error) {
      message = error.message;
    }
    expect(message).toContain('shop_prod');
    expect(message).not.toContain('private-user');
    expect(message).not.toContain('private-password');
    expect(message).not.toContain('mongodb://');
  });

  it('accepts only dev/test suffixes unless the explicit override is passed', () => {
    expect(assertSafeDatabaseUri('mongodb://host/shop_test')).toBe('shop_test');
    expect(assertSafeDatabaseUri('mongodb://host/shop_prod', true)).toBe('shop_prod');
    expect(() => assertSafeDatabaseUri('mongodb://host/shop_prod')).toThrow('shop_prod');
  });
});
