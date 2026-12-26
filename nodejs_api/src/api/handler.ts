import { NetEaseService } from '../services/netease.js';
import { KugouService } from '../services/kugou.js';
import { KuwoService } from '../services/kuwo.js';
import { logger } from '../utils/logger.js';

const VALID_PROVIDERS = ['netease', 'kugou', 'kuwo'];

// Simple in-memory LRU cache with TTL
class ApiCache {
  private cache = new Map<string, { data: any; expiry: number }>();
  private maxSize: number;
  private defaultTtl: number;

  constructor(maxSize = 500, defaultTtl = 30 * 60 * 1000) {
    this.maxSize = maxSize;
    this.defaultTtl = defaultTtl;
  }

  get(key: string): any | undefined {
    const entry = this.cache.get(key);
    if (!entry) return undefined;
    if (Date.now() > entry.expiry) {
      this.cache.delete(key);
      return undefined;
    }
    // Move to end (most recently used)
    this.cache.delete(key);
    this.cache.set(key, entry);
    return entry.data;
  }

  set(key: string, data: any, ttl?: number): void {
    // Evict oldest if at capacity
    if (this.cache.size >= this.maxSize) {
      const firstKey = this.cache.keys().next().value;
      if (firstKey !== undefined) this.cache.delete(firstKey);
    }
    this.cache.set(key, {
      data,
      expiry: Date.now() + (ttl ?? this.defaultTtl),
    });
  }

  clear(): void {
    this.cache.clear();
  }

  get size(): number {
    return this.cache.size;
  }
}

export class ApiHandler {
  private netease: NetEaseService;
  private kugou: KugouService;
  private kuwo: KuwoService;
  private cache: ApiCache;

  constructor() {
    this.netease = new NetEaseService();
    this.kugou = new KugouService();
    this.kuwo = new KuwoService();
    this.cache = new ApiCache();

    // Clear cache periodically
    setInterval(() => {
      logger.debug(`[Cache] Size: ${this.cache.size}`);
    }, 5 * 60 * 1000);
  }

  private validateProvider(provider: string): void {
    if (!VALID_PROVIDERS.includes(provider)) {
      throw new Error(`Unknown provider: ${provider}. Valid: ${VALID_PROVIDERS.join(', ')}`);
    }
  }

  async search(provider: string, query: string, type: string, limit: number, offset: number) {
    this.validateProvider(provider);

    const cacheKey = `search:${provider}:${query}:${type}:${limit}:${offset}`;
    const cached = this.cache.get(cacheKey);
    if (cached) {
      logger.debug(`[Cache] Hit: ${cacheKey}`);
      return cached;
    }

    logger.info(`[${provider}] search: "${query}" type=${type} limit=${limit} offset=${offset}`);

    let result;
    switch (provider) {
      case 'netease': result = await this.netease.search(query, type, limit, offset); break;
      case 'kugou': result = await this.kugou.search(query, type, limit, Math.floor(offset / limit) + 1); break;
      case 'kuwo': result = await this.kuwo.search(query, type, limit, offset); break;
      default: throw new Error(`Provider ${provider} not implemented`);
    }

    // Cache search results for 10 minutes
    this.cache.set(cacheKey, result, 10 * 60 * 1000);
    return result;
  }

  async getSongUrl(provider: string, id: string, quality: string, hash?: string, albumId?: string, albumAudioId?: number): Promise<string> {
    this.validateProvider(provider);

    // Song URLs expire, use short TTL (5 min)
    const cacheKey = `url:${provider}:${id}:${hash}:${quality}:${albumId}`;
    const cached = this.cache.get(cacheKey);
    if (cached) {
      logger.debug(`[Cache] Hit: ${cacheKey}`);
      return cached;
    }

    logger.info(`[${provider}] getSongUrl: id=${id} hash=${hash} quality=${quality}`);

    let result: string;
    switch (provider) {
      case 'netease': result = await this.netease.getSongUrl(id, quality); break;
      case 'kugou': result = await this.kugou.getSongUrl(hash || id, quality === 'standard' ? '128' : quality === 'high' ? '320' : quality, albumId || '0', albumAudioId || 0); break;
      case 'kuwo': result = await this.kuwo.getSongUrl(id, quality); break;
      default: throw new Error(`Provider ${provider} not implemented`);
    }

    // Cache URLs for 5 minutes (they expire)
    this.cache.set(cacheKey, result, 5 * 60 * 1000);
    return result;
  }

  async getLyric(provider: string, id: string, albumId?: string) {
    this.validateProvider(provider);

    const cacheKey = `lyric:${provider}:${id}:${albumId}`;
    const cached = this.cache.get(cacheKey);
    if (cached) {
      logger.debug(`[Cache] Hit: ${cacheKey}`);
      return cached;
    }

    logger.info(`[${provider}] getLyric: id=${id}`);

    let result;
    switch (provider) {
      case 'netease': result = await this.netease.getLyric(id); break;
      case 'kugou': result = await this.kugou.getLyric(id, albumId || '0'); break;
      case 'kuwo': result = await this.kuwo.getLyric(id); break;
      default: throw new Error(`Provider ${provider} not implemented`);
    }

    // Lyrics rarely change, cache for 30 minutes
    this.cache.set(cacheKey, result, 30 * 60 * 1000);
    return result;
  }

  async getSongDetail(provider: string, id: string) {
    this.validateProvider(provider);

    const cacheKey = `detail:${provider}:${id}`;
    const cached = this.cache.get(cacheKey);
    if (cached) return cached;

    logger.info(`[${provider}] getSongDetail: id=${id}`);

    let result;
    switch (provider) {
      case 'netease': result = await this.netease.getSongDetail([id]); break;
      case 'kugou': result = await this.kugou.getSongDetail(id); break;
      case 'kuwo': result = await this.kuwo.getSongDetail(id); break;
      default: throw new Error(`Provider ${provider} not implemented`);
    }

    this.cache.set(cacheKey, result);
    return result;
  }

  async getAlbumDetail(provider: string, id: string) {
    this.validateProvider(provider);

    const cacheKey = `album:${provider}:${id}`;
    const cached = this.cache.get(cacheKey);
    if (cached) return cached;

    logger.info(`[${provider}] getAlbumDetail: id=${id}`);

    let result;
    switch (provider) {
      case 'netease': result = await this.netease.getAlbumDetail(id); break;
      default: throw new Error(`Album detail not supported for ${provider}`);
    }

    this.cache.set(cacheKey, result);
    return result;
  }

  async getPlaylistDetail(provider: string, id: string) {
    this.validateProvider(provider);

    const cacheKey = `playlist:${provider}:${id}`;
    const cached = this.cache.get(cacheKey);
    if (cached) return cached;

    logger.info(`[${provider}] getPlaylistDetail: id=${id}`);

    let result;
    switch (provider) {
      case 'netease': result = await this.netease.getPlaylistDetail(id); break;
      default: throw new Error(`Playlist detail not supported for ${provider}`);
    }

    this.cache.set(cacheKey, result);
    return result;
  }

  async getArtistDetail(provider: string, id: string) {
    this.validateProvider(provider);

    const cacheKey = `artist:${provider}:${id}`;
    const cached = this.cache.get(cacheKey);
    if (cached) return cached;

    logger.info(`[${provider}] getArtistDetail: id=${id}`);

    let result;
    switch (provider) {
      case 'netease': result = await this.netease.getArtistDetail(id); break;
      default: throw new Error(`Artist detail not supported for ${provider}`);
    }

    this.cache.set(cacheKey, result);
    return result;
  }

  // === Login methods ===
  async getLoginQrKey(provider: string): Promise<{ key: string; qrUrl: string }> {
    this.validateProvider(provider);

    logger.info(`[${provider}] getLoginQrKey`);

    switch (provider) {
      case 'netease': return await this.netease.getLoginQrKey();
      case 'kugou': return { key: '', qrUrl: '' }; // TODO: Implement Kugou login
      case 'kuwo': return { key: '', qrUrl: '' }; // TODO: Implement Kuwo login
      default: throw new Error(`Login not supported for ${provider}`);
    }
  }

  async checkLoginQr(provider: string, key: string): Promise<{ code: number; message: string; profile?: any }> {
    this.validateProvider(provider);

    logger.info(`[${provider}] checkLoginQr: key=${key}`);

    switch (provider) {
      case 'netease': return await this.netease.checkLoginQr(key);
      case 'kugou': return { code: 800, message: 'Not implemented' };
      case 'kuwo': return { code: 800, message: 'Not implemented' };
      default: throw new Error(`Login not supported for ${provider}`);
    }
  }

  async getLoginStatus(provider: string): Promise<{ logged: boolean; profile?: any }> {
    this.validateProvider(provider);

    logger.info(`[${provider}] getLoginStatus`);

    switch (provider) {
      case 'netease': return await this.netease.getLoginStatus();
      case 'kugou': return { logged: false };
      case 'kuwo': return { logged: false };
      default: throw new Error(`Login not supported for ${provider}`);
    }
  }

  async logout(provider: string): Promise<void> {
    this.validateProvider(provider);

    logger.info(`[${provider}] logout`);

    switch (provider) {
      case 'netease': await this.netease.logout(); break;
      case 'kugou': break; // TODO: Implement Kugou logout
      case 'kuwo': break; // TODO: Implement Kuwo logout
      default: throw new Error(`Logout not supported for ${provider}`);
    }
  }

  async getUserProfile(provider: string): Promise<any> {
    this.validateProvider(provider);

    logger.info(`[${provider}] getUserProfile`);

    switch (provider) {
      case 'netease': return await this.netease.getUserProfile();
      case 'kugou': return null;
      case 'kuwo': return null;
      default: throw new Error(`User profile not supported for ${provider}`);
    }
  }
}
