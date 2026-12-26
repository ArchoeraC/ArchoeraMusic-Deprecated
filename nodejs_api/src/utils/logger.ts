import pino, { Logger } from 'pino';

// Simple logger to stderr
export const logger: Logger = pino({
  level: process.env.LOG_LEVEL || 'info',
  transport: process.env.NODE_ENV !== 'production'
    ? { target: 'pino/file', options: { destination: process.stderr.fd } }
    : undefined,
});
