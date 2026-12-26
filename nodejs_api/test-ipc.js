#!/usr/bin/env node

/**
 * IPC 通信测试脚本
 * 用于测试 Node.js 后端的 stdin/stdout 通信
 */

import { spawn } from 'child_process';
import { fileURLToPath } from 'url';
import { dirname, join } from 'path';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

console.log('🎵 Archoera Music IPC 测试\n');

// 启动后端进程
const backend = spawn('node', ['dist/index.js'], {
  cwd: join(__dirname),
  stdio: ['pipe', 'pipe', 'pipe'],
});

let requestId = 0;
const tests = [
  {
    name: '网易云搜索 - 周杰伦',
    method: 'netease.search',
    params: ['周杰伦', 'song', 5, 0],
  },
  {
    name: '酷狗搜索 - 陈奕迅',
    method: 'kugou.search',
    params: ['陈奕迅', 'song', 5, 1],
  },
  {
    name: '酷我搜索 - 林俊杰',
    method: 'kuwo.search',
    params: ['林俊杰', 'song', 5, 0],
  },
];

let currentTestIndex = 0;
let buffer = '';

// 处理响应
backend.stdout.on('data', (data) => {
  buffer += data.toString();
  const lines = buffer.split('\n');
  buffer = lines.pop() || '';

  for (const line of lines) {
    if (!line.trim()) continue;

    try {
      const response = JSON.parse(line);
      
      if (response.id === 0) {
        console.log('✅ 后端启动成功，开始测试...\n');
        runNextTest();
        continue;
      }

      const test = tests[currentTestIndex - 1];
      console.log(`📋 测试：${test?.name || 'Unknown'}`);
      console.log(`   状态：${response.success ? '✅ 成功' : '❌ 失败'}`);
      
      if (response.success && response.data) {
        if (response.data.songs) {
          console.log(`   结果：找到 ${response.data.songs.length} 首歌曲`);
          if (response.data.songs.length > 0) {
            const first = response.data.songs[0];
            console.log(`   第一首：${first.title} - ${first.artist}`);
          }
        }
      } else if (response.error) {
        console.log(`   错误：${response.error}`);
      }
      console.log('');

      runNextTest();
    } catch (e) {
      console.error('解析响应失败:', e);
    }
  }
});

// 监听错误
backend.stderr.on('data', (data) => {
  console.error('[后端日志]', data.toString());
});

backend.on('close', (code) => {
  console.log(`\n后端进程退出，代码：${code}`);
  process.exit(code || 0);
});

// 运行下一个测试
function runNextTest() {
  if (currentTestIndex >= tests.length) {
    console.log('🎉 所有测试完成！');
    backend.stdin.end();
    return;
  }

  const test = tests[currentTestIndex];
  currentTestIndex++;

  const request = {
    id: ++requestId,
    method: test.method,
    params: test.params,
  };

  console.log(`🔍 发送请求：${test.method}`);
  backend.stdin.write(JSON.stringify(request) + '\n');
}

// 超时处理
setTimeout(() => {
  console.error('❌ 测试超时，强制退出');
  backend.kill();
  process.exit(1);
}, 60000);
