import axios, { AxiosInstance, InternalAxiosRequestConfig } from 'axios';
import CryptoJS from 'crypto-js';
import { logger } from '../utils/logger.js';
import type { Song, SearchResults, Lyric } from '../types/index.js';

const KUGOU_APPID = 1005;
const KUGOU_CLIENTVER = '12089';
const KUGOU_SECRET = 'OIlwieks28dk2k092lksi2UIkp';
const KUGOU_KEY_SECRET = '57ae12eb6890223e355ccfcb74edf70d';

interface KugouCookie {
  dfid: string;
  mid: string;
  token?: string;
  userid?: number;
}

export class KugouService {
  private http: AxiosInstance;
  private cookie: KugouCookie;

  constructor() {
    this.http = axios.create({
      baseURL: 'https://gateway.kugou.com',
      timeout: 15000,
    });

    this.cookie = {
      dfid: this.generateDfid(),
      mid: this.generateMid(),
    };

    this.setupInterceptors();
  }

  private generateDfid(): string {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    return Array.from({ length: 24 }, () =>
      chars.charAt(Math.floor(Math.random() * chars.length))
    ).join('');
  }

  private generateMid(): string {
    return Array.from({ length: 32 }, () =>
      Math.floor(Math.random() * 16).toString(16)
    ).join('');
  }

  private signatureAndroid(params: Record<string, any>, data: string = ''): string {
    const paramsString = Object.keys(params)
      .sort()
      .map((key) => `${key}=${typeof params[key] === 'object' ? JSON.stringify(params[key]) : params[key]}`)
      .join('');
    return CryptoJS.MD5(`${KUGOU_SECRET}${paramsString}${data}${KUGOU_SECRET}`).toString();
  }

  private signKey(hash: string, mid: string, userid: number = 0): string {
    return CryptoJS.MD5(`${hash}${KUGOU_KEY_SECRET}${KUGOU_APPID}${mid}${userid}`).toString();
  }

  private getDefaultParams(): Record<string, any> {
    return {
      dfid: this.cookie.dfid,
      mid: this.cookie.mid,
      uuid: '-',
      appid: KUGOU_APPID,
      clientver: KUGOU_CLIENTVER,
      clienttime: Math.floor(Date.now() / 1000),
    };
  }

  private setupInterceptors() {
    this.http.interceptors.request.use((cfg: InternalAxiosRequestConfig) => {
      logger.debug(`[Kugou] ${cfg.method?.toUpperCase()} ${cfg.url}`);
      return cfg;
    });

    this.http.interceptors.response.use(
      (response) => response,
      (error) => {
        logger.error(`[Kugou] Request failed: ${error.message}`);
        throw error;
      }
    );
  }

  private async request(options: {
    url: string;
    method: 'GET' | 'POST';
    params?: Record<string, any>;
    data?: any;
    encryptKey?: boolean;
    notSign?: boolean;
    headers?: Record<string, string>;
    xRouter?: string;
  }): Promise<any> {
    const defaultParams = this.getDefaultParams();
    const params = { ...defaultParams, ...options.params };

    if (this.cookie.token) params.token = this.cookie.token;
    if (this.cookie.userid && this.cookie.userid !== 0) params.userid = this.cookie.userid;

    params.clienttime = Math.floor(Date.now() / 1000);

    if (options.encryptKey && params.hash) {
      params.key = this.signKey(params.hash, this.cookie.mid, params.userid || 0);
    }

    if (!options.notSign) {
      const dataStr = typeof options.data === 'object' ? JSON.stringify(options.data) : options.data || '';
      params.signature = this.signatureAndroid(params, dataStr);
    }

    const headers: Record<string, string> = {
      'User-Agent': 'Android15-1070-12089-46-0-DiscoveryDRADProtocol-wifi',
      dfid: this.cookie.dfid,
      clienttime: String(params.clienttime),
      mid: this.cookie.mid,
      'kg-rc': '1',
      'kg-thash': '5d816a0',
      'kg-rec': '1',
      'kg-rf': 'B9EDA08A64250DEFFBCADDEE00F8F25F',
      ...options.headers,
    };

    if (options.xRouter) {
      headers['x-router'] = options.xRouter;
    }

    const response = await this.http.request({
      url: options.url,
      method: options.method,
      params,
      data: options.data,
      headers,
      withCredentials: true,
    });

    return response.data;
  }

  async search(
    query: string,
    type: string = 'song',
    limit: number = 30,
    page: number = 1
  ): Promise<SearchResults> {
    const validTypes = ['special', 'lyric', 'song', 'album', 'author', 'mv'];
    const searchType = validTypes.includes(type) ? type : 'song';

    try {
      const data = await this.request({
        url: searchType === 'song' ? '/v3/search/song' : `/v1/search/${searchType}`,
        method: 'GET',
        params: {
          albumhide: 0,
          iscorrection: 1,
          keyword: query,
          nocollect: 0,
          page,
          pagesize: limit,
          platform: 'AndroidFilter',
        },
        xRouter: 'complexsearch.kugou.com',
      });

      const list = data.data?.lists || data.data?.info || [];

      return {
        songs: searchType === 'song' ? list.map((song: any) => this.parseSong(song)) : [],
        albums: searchType === 'album' ? list.map((album: any) => this.parseAlbum(album)) : [],
        artists: searchType === 'author' ? list.map((artist: any) => this.parseArtist(artist)) : [],
        playlists: [],
        total: data.data?.total || 0,
      };
    } catch (error: any) {
      logger.error('[Kugou] Search failed:', error.message || error);
      throw error;
    }
  }

  async getSongDetail(hash: string): Promise<Song> {
    try {
      const data = await this.request({
        url: '/v1/audio/audio',
        method: 'GET',
        params: { hash, album_id: 0 },
        xRouter: 'kmr.service.kugou.com',
      });

      const songData = data.data?.[0];
      if (songData) return this.parseSong(songData);
      throw new Error('Song not found');
    } catch (error: any) {
      logger.error('[Kugou] Get song detail failed:', error.message || error);
      throw error;
    }
  }

  async getSongUrl(
    hash: string,
    quality: string = '128',
    albumId: string = '0',
    albumAudioId: number = 0
  ): Promise<string> {
    const magicQualities = ['piano', 'acappella', 'subwoofer', 'ancient', 'dj', 'surnay'];
    const requestQuality = magicQualities.includes(quality) ? `magic_${quality}` : quality;

    try {
      const data = await this.request({
        url: '/v5/url',
        method: 'GET',
        params: {
          album_id: Number(albumId) || 0,
          area_code: 1,
          hash: hash.toLowerCase(),
          ssa_flag: 'is_fromtrack',
          version: 11430,
          page_id: 151369488,
          quality: requestQuality || 128,
          album_audio_id: Number(albumAudioId) || 0,
          behavior: 'play',
          pid: 2,
          cmd: 26,
          pidversion: 3001,
          IsFreePart: 0,
          ppage_id: '463467626,350369493,788954147',
          cdnBackup: 1,
          module: '',
          clientver: 11430,
        },
        encryptKey: true,
        notSign: true,
        xRouter: 'trackercdn.kugou.com',
      });

      const url = data.data?.url || data.url;
      if (url) return url;
      throw new Error('Song URL not available');
    } catch (error: any) {
      logger.error('[Kugou] Get song URL failed:', error.message || error);
      throw error;
    }
  }

  async getLyric(hash: string, albumId: string = '0'): Promise<Lyric> {
    try {
      const data = await this.request({
        url: '/v1/lyric',
        method: 'GET',
        params: { hash, album_id: albumId, accesskey: '' },
        xRouter: 'krcservice.kugou.com',
      });

      return {
        lrc: data.content || '',
        tlyric: '',
        romalrc: '',
      };
    } catch (error: any) {
      logger.error('[Kugou] Get lyric failed:', error.message || error);
      throw error;
    }
  }

  private parseSong(data: any): Song {
    return {
      id: data.hash || data.audio_id || String(data.id),
      title: data.songname || data.filename?.replace(/ - .+$/, '') || data.name || 'Unknown',
      artist: data.singername || data.author || 'Unknown',
      album: data.album_name || data.album?.name,
      duration: data.duration || Math.round((data.file?.duration || 0) / 1000) || 0,
      cover: data.album_sizable_cover || data.album?.img || data.img,
      hash: data.hash,
      albumId: String(data.album_id || data.albumid || '0'),
      albumAudioId: data.album_audio_id,
    };
  }

  private parseAlbum(data: any): any {
    return {
      id: String(data.albumid || data.id),
      name: data.albumname || data.name || 'Unknown',
      artist: data.singername || data.author || 'Unknown',
      cover: data.img || data.albumimg,
    };
  }

  private parseArtist(data: any): any {
    return {
      id: String(data.singerid || data.id),
      name: data.singername || data.name || 'Unknown',
      cover: data.img || data.singerimg,
    };
  }
}
