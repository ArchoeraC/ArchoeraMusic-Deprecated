export interface Song {
  id: string;
  title: string;
  artist: string;
  album?: string;
  duration: number;
  url?: string;
  cover?: string;
  hash?: string;
  albumId?: string;
  albumAudioId?: number;
  quality?: Quality;
}

export interface Album {
  id: string;
  name: string;
  artist: string;
  cover?: string;
  publishTime?: string;
  songs?: Song[];
}

export interface Artist {
  id: string;
  name: string;
  cover?: string;
  description?: string;
  songCount?: number;
}

export interface Playlist {
  id: string;
  name: string;
  cover?: string;
  description?: string;
  creator?: string;
  songs?: Song[];
  trackCount?: number;
}

export interface Lyric {
  lrc: string;
  tlyric: string;
  romalrc: string;
}

export interface SearchResults {
  songs: Song[];
  albums: Album[];
  artists: Artist[];
  playlists: Playlist[];
  total: number;
}

export enum Quality {
  Standard = 'standard',
  High = 'high',
  Lossless = 'lossless',
  HiRes = 'hires',
}
