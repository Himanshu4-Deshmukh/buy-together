import { RolesGuard } from './roles.guard';

describe('RolesGuard', () => {
  const reflector = { getAllAndOverride: jest.fn().mockReturnValue(['ADMIN', 'SUPER_ADMIN']) };
  const guard = new RolesGuard(reflector as any);
  const contextFor = (roles: string[]) => ({
    getHandler: () => ({}),
    getClass: () => ({}),
    switchToHttp: () => ({ getRequest: () => ({ user: { roles } }) }),
  }) as any;

  it('denies users without an administrator role on admin routes', () => {
    expect(guard.canActivate(contextFor(['CUSTOMER']))).toBe(false);
  });

  it('allows an administrator on admin routes', () => {
    expect(guard.canActivate(contextFor(['ADMIN']))).toBe(true);
  });
});
