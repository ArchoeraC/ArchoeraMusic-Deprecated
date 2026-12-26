import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { ApiHandler } from './api/handler.js';
import { logger } from './utils/logger.js';

const PORT = parseInt(process.env.ARCHOERA_PORT || '10721', 10);
const HOST = process.env.ARCHOERA_HOST || '127.0.0.1';

const app = express();

// Middleware
app.use(cors());
app.use(helmet({ contentSecurityPolicy: false }));
app.use(express.json());

// Handler
const handler = new ApiHandler();

// Health check
app.get('/api/health', (_req, res) => {
  res.json({ status: 'ok', version: '1.1.0', uptime: process.uptime() });
});

// === Search routes ===
app.get('/api/:provider/search', async (req, res) => {
  try {
    const { provider } = req.params;
    const query = String(req.query.q || req.query.keyword || '');
    const type = String(req.query.type || 'song');
    const limit = Math.min(parseInt(String(req.query.limit), 10) || 30, 100);
    const offset = parseInt(String(req.query.offset), 10) || 0;

    if (!query.trim()) {
      res.status(400).json({ success: false, error: 'Missing search query' });
      return;
    }

    const result = await handler.search(provider, query, type, limit, offset);
    res.json({ success: true, data: result });
  } catch (error: any) {
    logger.error(`Search error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

// === Song URL routes ===
app.get('/api/:provider/song/url', async (req, res) => {
  try {
    const { provider } = req.params;
    const id = String(req.query.id || '');
    const hash = String(req.query.hash || '');
    const quality = String(req.query.quality || 'standard');
    const albumId = String(req.query.albumId || req.query.album_id || '0');
    const albumAudioId = parseInt(String(req.query.albumAudioId || req.query.album_audio_id || '0'), 10);

    if (!id && !hash) {
      res.status(400).json({ success: false, error: 'Missing song id or hash' });
      return;
    }

    const url = await handler.getSongUrl(provider, id || hash, quality, hash, albumId, albumAudioId);
    res.json({ success: true, data: url });
  } catch (error: any) {
    logger.error(`Get song URL error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

// === Lyric routes ===
app.get('/api/:provider/lyric', async (req, res) => {
  try {
    const { provider } = req.params;
    const id = String(req.query.id || '');
    const hash = String(req.query.hash || '');
    const albumId = String(req.query.albumId || req.query.album_id || '0');

    if (!id && !hash) {
      res.status(400).json({ success: false, error: 'Missing song id or hash' });
      return;
    }

    const lyric = await handler.getLyric(provider, id || hash, albumId);
    res.json({ success: true, data: lyric });
  } catch (error: any) {
    logger.error(`Get lyric error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

// === Song detail routes ===
app.get('/api/:provider/song/detail', async (req, res) => {
  try {
    const { provider } = req.params;
    const id = String(req.query.id || '');

    if (!id) {
      res.status(400).json({ success: false, error: 'Missing song id' });
      return;
    }

    const song = await handler.getSongDetail(provider, id);
    res.json({ success: true, data: song });
  } catch (error: any) {
    logger.error(`Get song detail error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

// === Album detail routes ===
app.get('/api/:provider/album', async (req, res) => {
  try {
    const { provider } = req.params;
    const id = String(req.query.id || '');

    if (!id) {
      res.status(400).json({ success: false, error: 'Missing album id' });
      return;
    }

    const album = await handler.getAlbumDetail(provider, id);
    res.json({ success: true, data: album });
  } catch (error: any) {
    logger.error(`Get album detail error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

// === Playlist detail routes ===
app.get('/api/:provider/playlist', async (req, res) => {
  try {
    const { provider } = req.params;
    const id = String(req.query.id || '');

    if (!id) {
      res.status(400).json({ success: false, error: 'Missing playlist id' });
      return;
    }

    const playlist = await handler.getPlaylistDetail(provider, id);
    res.json({ success: true, data: playlist });
  } catch (error: any) {
    logger.error(`Get playlist detail error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

// === Artist detail routes ===
app.get('/api/:provider/artist', async (req, res) => {
  try {
    const { provider } = req.params;
    const id = String(req.query.id || '');

    if (!id) {
      res.status(400).json({ success: false, error: 'Missing artist id' });
      return;
    }

    const artist = await handler.getArtistDetail(provider, id);
    res.json({ success: true, data: artist });
  } catch (error: any) {
    logger.error(`Get artist detail error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

// === Login routes ===
app.get('/api/:provider/login/qr-key', async (req, res) => {
  try {
    const { provider } = req.params;
    const result = await handler.getLoginQrKey(provider);
    res.json({ success: true, data: result });
  } catch (error: any) {
    logger.error(`Get QR key error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/:provider/login/qr-check', async (req, res) => {
  try {
    const { provider } = req.params;
    const key = String(req.query.key || '');

    if (!key) {
      res.status(400).json({ success: false, error: 'Missing key' });
      return;
    }

    const result = await handler.checkLoginQr(provider, key);
    res.json(result);
  } catch (error: any) {
    logger.error(`Check QR status error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/:provider/login/status', async (req, res) => {
  try {
    const { provider } = req.params;
    const result = await handler.getLoginStatus(provider);
    res.json({ success: true, data: result });
  } catch (error: any) {
    logger.error(`Get login status error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/:provider/login/logout', async (req, res) => {
  try {
    const { provider } = req.params;
    await handler.logout(provider);
    res.json({ success: true, message: 'Logged out' });
  } catch (error: any) {
    logger.error(`Logout error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/:provider/user/profile', async (req, res) => {
  try {
    const { provider } = req.params;
    const result = await handler.getUserProfile(provider);
    res.json({ success: true, data: result });
  } catch (error: any) {
    logger.error(`Get user profile error: ${error.message}`);
    res.status(500).json({ success: false, error: error.message });
  }
});

// Start server
app.listen(PORT, HOST, () => {
  logger.info(`Archoera API server listening on http://${HOST}:${PORT}`);
});

// Graceful shutdown
process.on('SIGINT', () => {
  logger.info('Shutting down...');
  process.exit(0);
});

process.on('SIGTERM', () => {
  logger.info('Shutting down...');
  process.exit(0);
});
