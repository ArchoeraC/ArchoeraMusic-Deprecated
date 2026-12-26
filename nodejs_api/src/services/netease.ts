import axios, { AxiosInstance } from 'axios';
import { config } from '../config/index.js';
import { logger } from '../utils/logger.js';
import type { Song, Album, Artist, Playlist, SearchResults, Lyric } from '../types/index.js';

export class NetEaseService {
  private http: AxiosInstance;

  constructor() {
    this.http = axios.create({
      baseURL: config.netease.baseUrl,
      timeout: 15000,
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        Referer: 'https://music.163.com/',
      },
    });

    this.setupInterceptors();
  }

  private setupInterceptors() {
    this.http.interceptors.request.use((cfg) => {
      logger.debug(`[Netease] ${cfg.method?.toUpperCase()} ${cfg.url}`);
      return cfg;
    });

    this.http.interceptors.response.use(
      (response) => response,
      (error) => {
        logger.error(`[Netease] Request failed: ${error.message}`);
        throw error;
      }
    );
  }

  async search(
    query: string,
    type: string = 'song',
    limit: number = 20,
    offset: number = 0
  ): Promise<SearchResults> {
    const typeMap: Record<string, number> = {
      song: 1,
      album: 10,
      artist: 100,
      playlist: 1000,
    };

    const searchType = typeMap[type] || 1;

    try {
      const response = await this.http.get('/cloudsearch', {
        params: { s: query, type: searchType, limit, offset },
      });

      const data = response.data;

      return {
        songs: (data.result?.songs || []).map((song: any) => this.parseSong(song)),
        albums: (data.result?.albums || []).map((album: any) => this.parseAlbum(album)),
        artists: (data.result?.artists || []).map((artist: any) => this.parseArtist(artist)),
        playlists: (data.result?.playlists || []).map((playlist: any) => this.parsePlaylist(playlist)),
        total: data.result?.songCount || 0,
      };
    } catch (error: any) {
      logger.error('[Netease] Search failed:', error.message || error);
      throw error;
    }
  }

  async getSongDetail(ids: string[]): Promise<Song[]> {
    try {
      const response = await this.http.get('/song/detail', {
        params: { ids: ids.join(',') },
      });

      if (response.data.songs && response.data.songs.length > 0) {
        return response.data.songs.map((song: any) => this.parseSong(song));
      }

      throw new Error('Song not found');
    } catch (error: any) {
      logger.error('[Netease] Get song detail failed:', error.message || error);
      throw error;
    }
  }

  async getSongUrl(id: string, quality: string = 'standard'): Promise<string> {
    const qualityMap: Record<string, number> = {
      standard: 0,
      high: 1,
      lossless: 2,
      hires: 3,
    };

    try {
      const response = await this.http.post('/song/enhance/player/url', {
        ids: [id],
        br: qualityMap[quality] || 0,
      });

      const data = response.data.data?.[0];
      if (data && data.url) {
        return data.url;
      }

      throw new Error('Song URL not available');
    } catch (error: any) {
      logger.error('[Netease] Get song URL failed:', error.message || error);
      throw error;
    }
  }

  async getAlbumDetail(id: string): Promise<Album> {
    try {
      const response = await this.http.get('/album', { params: { id } });
      return this.parseAlbum(response.data.album);
    } catch (error: any) {
      logger.error('[Netease] Get album detail failed:', error.message || error);
      throw error;
    }
  }

  async getArtistDetail(id: string): Promise<Artist> {
    try {
      const response = await this.http.get('/artist', { params: { id } });
      return this.parseArtist(response.data.artist);
    } catch (error: any) {
      logger.error('[Netease] Get artist detail failed:', error.message || error);
      throw error;
    }
  }

  async getPlaylistDetail(id: string): Promise<Playlist> {
    try {
      const response = await this.http.get('/playlist/detail', { params: { id } });
      return this.parsePlaylist(response.data.result || response.data.playlist);
    } catch (error: any) {
      logger.error('[Netease] Get playlist detail failed:', error.message || error);
      throw error;
    }
  }

  async getLyric(id: string): Promise<Lyric> {
    try {
      const response = await this.http.get('/lyric', { params: { id } });
      return {
        lrc: response.data.lrc?.lyric || '',
        tlyric: response.data.tlyric?.lyric || '',
        romalrc: response.data.romalrc?.lyric || '',
      };
    } catch (error: any) {
      logger.error('[Netease] Get lyric failed:', error.message || error);
      throw error;
    }
  }

  // === Login methods ===
  async getLoginQrKey(): Promise<{ key: string; qrUrl: string }> {
    try {
      const response = await this.http.get('/login/qrcode/unikey', { params: { type: 3 } });
      const key = response.data.unikey;
      const qrUrl = `https://music.163.com/login?codekey=${key}`;
      return { key, qrUrl };
    } catch (error: any) {
      logger.error('[Netease] Get QR key failed:', error.message || error);
      throw error;
    }
  }

  async checkLoginQr(key: string): Promise<{ code: number; message: string; profile?: any }> {
    try {
      const response = await this.http.get('/login/qrcode/check', { params: { key, type: 3 } });
      const code = response.data.code || 800;
      const message = response.data.message || '';
      const profile = response.data.profile;
      return { code, message, profile };
    } catch (error: any) {
      logger.error('[Netease] Check QR status failed:', error.message || error);
      throw error;
    }
  }

  async getLoginStatus(): Promise<{ logged: boolean; profile?: any }> {
    try {
      const response = await this.http.get('/login/status');
      return {
        logged: response.data.profile != null,
        profile: response.data.profile,
      };
    } catch (error: any) {
      logger.error('[Netease] Get login status failed:', error.message || error);
      throw error;
    }
  }

  async logout(): Promise<void> {
    try {
      await this.http.get('/login/logout');
    } catch (error: any) {
      logger.error('[Netease] Logout failed:', error.message || error);
      throw error;
    }
  }

  async getUserProfile(): Promise<any> {
    try {
      const response = await this.http.get('/user/detail');
      return response.data.profile;
    } catch (error: any) {
      logger.error('[Netease] Get user profile failed:', error.message || error);
      throw error;
    }
  }

  private parseSong(data: any): Song {
    return {
      id: String(data.id),
      title: data.name,
      artist: data.artists?.map((a: any) => a.name).join(', ') || 'Unknown',
      album: data.album?.name,
      duration: Math.round((data.duration || 0) / 1000),
      cover: data.album?.picUrl,
      albumId: data.album?.id ? String(data.album.id) : undefined,
    };
  }

  private parseAlbum(data: any): Album {
    return {
      id: String(data.id),
      name: data.name,
      artist: data.artist?.name || 'Unknown',
      cover: data.picUrl,
      publishTime: data.publishTime,
      songs: data.songs?.map((song: any) => this.parseSong(song)),
    };
  }

  private parseArtist(data: any): Artist {
    return {
      id: String(data.id),
      name: data.name,
      cover: data.picUrl,
      description: data.briefDesc,
      songCount: data.musicSize,
    };
  }

  private parsePlaylist(data: any): Playlist {
    return {
      id: String(data.id),
      name: data.name,
      cover: data.coverImgUrl,
      description: data.description,
      creator: data.creator?.nickname,
      trackCount: data.trackCount,
    };
  }
}
