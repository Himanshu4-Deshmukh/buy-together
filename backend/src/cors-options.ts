import type { CorsOptions } from '@nestjs/common/interfaces/external/cors-options.interface';

function isLoopbackOrigin(origin: string): boolean {
  try {
    const parsed = new URL(origin);
    return (
      parsed.protocol === 'http:' &&
      (parsed.hostname === 'localhost' ||
        parsed.hostname === '127.0.0.1' ||
        parsed.hostname === '[::1]')
    );
  } catch {
    return false;
  }
}

export function createCorsOptions(
  frontendUrls: string | undefined,
  allowLocalhost: boolean,
): CorsOptions {
  const allowedOrigins = (frontendUrls ?? '')
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);

  return {
    origin: (origin, callback) => {
      if (
        !origin ||
        allowedOrigins.includes(origin) ||
        (allowLocalhost && isLoopbackOrigin(origin))
      ) {
        callback(null, true);
        return;
      }
      callback(null, false);
    },
    credentials: true,
  };
}
