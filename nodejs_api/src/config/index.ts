export const config = {
  server: {
    port: parseInt(process.env.ARCHOERA_PORT || '10721', 10),
    host: process.env.ARCHOERA_HOST || '127.0.0.1',
  },
  netease: {
    baseUrl: 'https://music.163.com',
    apiBaseUrl: process.env.NETEASE_API_URL || 'https://music.163.com/api',
  },
  kugou: {
    baseUrl: 'https://gateway.kugou.com',
    apiBaseUrl: process.env.KUGOU_API_URL || 'https://gateway.kugou.com',
  },
  kuwo: {
    baseUrl: 'http://www.kuwo.cn',
    apiBaseUrl: process.env.KUWO_API_URL || 'http://www.kuwo.cn/api/www',
  },
  cache: {
    ttl: parseInt(process.env.CACHE_TTL || '300', 10),
  },
};
