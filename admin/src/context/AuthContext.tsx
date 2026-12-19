import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import type { ReactNode } from 'react';
import {
  api,
  ApiError,
  clearSession,
  getStoredAccessToken,
  getStoredUser,
  registerAuthLostHandler,
  storeSession,
} from '../services/api';
import type { AuthResponse, AuthUser } from '../types/api';

interface AuthContextValue {
  user: AuthUser | null;
  loading: boolean;
  isAdmin: boolean;
  login: (email: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

function hasAdminRole(user: AuthUser | null): boolean {
  if (!user) return false;
  return user.roles.some((role) => role === 'ADMIN' || role === 'SUPER_ADMIN');
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<AuthUser | null>(() => getStoredUser());
  const [loading, setLoading] = useState(true);

  const handleAuthLost = useCallback(() => {
    setUser(null);
  }, []);

  useEffect(() => {
    registerAuthLostHandler(handleAuthLost);
    return () => registerAuthLostHandler(null);
  }, [handleAuthLost]);

  useEffect(() => {
    let active = true;
    async function hydrate() {
      const token = getStoredAccessToken();
      if (!token) {
        clearSession();
        if (active) {
          setUser(null);
          setLoading(false);
        }
        return;
      }
      try {
        const profile = await api.get<{ _id?: string; id?: string; fullName: string; email: string; roles: AuthUser['roles'] }>('/users/me');
        const nextUser: AuthUser = {
          id: profile.id || profile._id || '',
          fullName: profile.fullName,
          email: profile.email,
          roles: profile.roles || [],
        };
        if (!hasAdminRole(nextUser)) {
          clearSession();
          if (active) setUser(null);
        } else if (active) {
          setUser(nextUser);
        }
      } catch (error) {
        if (error instanceof ApiError && error.status === 401) {
          clearSession();
          if (active) setUser(null);
        }
      } finally {
        if (active) setLoading(false);
      }
    }
    void hydrate();
    return () => {
      active = false;
    };
  }, []);

  const login = useCallback(async (email: string, password: string) => {
    const response = await api.post<AuthResponse>('/auth/login', { email, password }, true);
    if (!hasAdminRole(response.user)) {
      throw new ApiError('This account does not have administrator access.', 403);
    }
    storeSession(response);
    setUser(response.user);
  }, []);

  const logout = useCallback(async () => {
    try {
      await api.post('/auth/logout');
    } catch {
      // Clear local session regardless of server logout result.
    } finally {
      clearSession();
      setUser(null);
    }
  }, []);

  const value = useMemo<AuthContextValue>(
    () => ({ user, loading, isAdmin: hasAdminRole(user), login, logout }),
    [user, loading, login, logout],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}
