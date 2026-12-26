import axios, { AxiosInstance } from 'axios';
import { config } from '../config/index.js';
import { logger } from '../utils/logger.js';
import type { Song, SearchResults, Lyric } from '../types/index.js';

export class KuwoService {
  private http: AxiosInstance;

  constructor() {
    this.http = axios.create({
      baseURL: config.kuwo.baseUrl,
      timeout: 15000,
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        Referer: 'http://www.kuwo.cn/',
        Secret: '0b62419731e6a3dc45ba1f7d5a24d03f',
      },
    });

    this.setupInterceptors();
  }

  private setupInterceptors() {
    this.http.interceptors.request.use((cfg) => {
      logger.debug(`[Kuwo] ${cfg.method?.toUpperCase()} ${cfg.url}`);
      return cfg;
    });

    this.http.interceptors.response.use(
      (response) => response,
      (error) => {
        logger.error(`[Kuwo] Request failed: ${error.message}`);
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
    try {
      const response = await this.http.get('/api/www/search/search', {
        params: {
          key: query,
          pn: Math.floor(offset / limit) + 1,
          rn: limit,
          httpsStatus: 1,
        },
      });

      const data = response.data;
      const searchType = type === 'song' ? 'music' : type;
      const searchData = data.data?.[searchType] || data.data;

      return {
        songs: (searchData?.data || []).map((song: any) => this.parseSong(song)),
        albums: [],
        artists: [],
        playlists: [],
        total: searchData?.total || 0,
      };
    } catch (error: any) {
      logger.error('[Kuwo] Search failed:', error);
      return { songs: [], albums: [], artists: [], playlists: [], total: 0 };
    }
  }

  async getSongDetail(id: string): Promise<Song> {
    try {
      const response = await this.http.get('/api/www/music/musicInfo', {
        params: { mid: id, httpsStatus: 1 },
      });

      const data = response.data;
      if (data.data && data.data.musicinfo) {
        return this.parseSong(data.data.musicinfo);
      }

      throw new Error('Song not found');
    } catch (error: any) {
      logger.error('[Kuwo] Get song detail failed:', error.message || error);
      throw error;
    }
  }

  async getSongUrl(id: string, quality: string = 'standard'): Promise<string> {
    const qualityMap: Record<string, string> = {
      standard: 'normal',
      high: 'high',
      lossless: 'lossless',
      hires: 'hires',
    };

    try {
      const response = await this.http.get('/api/www/music/playUrl', {
        params: {
          mid: id,
          type: qualityMap[quality] || 'normal',
          httpsStatus: 1,
        },
      });

      const data = response.data;
      if (data.data && data.data.url) return data.data.url;
      throw new Error('Song URL not available');
    } catch (error: any) {
      logger.error('[Kuwo] Get song URL failed:', error.message || error);
      throw error;
    }
  }

  async getLyric(id: string): Promise<Lyric> {
    try {
      const response = await this.http.get('/api/www/music/lyric', {
        params: { mid: id, httpsStatus: 1 },
      });

      const data = response.data;
      return {
        lrc: data.data?.lrclist?.[0]?.content || data.data?.lrc || '',
        tlyric: '',
        romalrc: '',
      };
    } catch (error: any) {
      logger.error('[Kuwo] Get lyric failed:', error.message || error);
      throw error;
    }
  }

  private parseSong(data: any): Song {
    return {
      id: String(data.MUSICRID || data.mid || data.id),
      title: data.name || data.musicName || 'Unknown',
      artist: data.artist || data.artists?.[0]?.name || 'Unknown',
      album: data.album || data.albumName,
      duration: Math.round((data.duration || 0) / 1000),
      cover: data.pic || data.img,
    };
  }
}
