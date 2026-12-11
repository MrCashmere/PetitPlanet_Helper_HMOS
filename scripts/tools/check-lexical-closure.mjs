import fs from 'node:fs';
import path from 'node:path';
import { root, walk } from './source-files.mjs';

function check(source) {
  const stack = [];
  let mode = 'code', start = 1, line = 1, previous = '', regexClass = false;
  const closing = { ')': '(', ']': '[', '}': '{' };
  for (let i = 0; i < source.length; i++) {
    const c = source[i], next = source[i+1];
    if (c === '\n') line++;
    if (mode === 'line') { if (c === '\n') mode='code'; continue; }
    if (mode === 'block') {
      if (c === '*' && next === '/') { i++; mode='code'; }
      continue;
    }
    if (mode !== 'code') {
      if (c === '\\') { if (next === '\n') line++; i++; continue; }
      if (mode === 'regex') {
        if (c === '\n') return '正则未闭合 @'+start;
        if (c === '[') regexClass=true;
        if (c === ']') regexClass=false;
        if (c === '/' && !regexClass) { mode='code'; previous='value'; }
      } else if (c === mode) {
        mode='code'; previous='value';
      } else if (mode === '\x60' && c === '$' && next === '{') {
        stack.push({token:'interpolation',line}); mode='code'; previous='{'; i++;
      } else if (mode !== '\x60' && c === '\n') return '字符串跨行 @'+start;
      continue;
    }
    if (/\s/.test(c)) continue;
    if (c === '/' && next === '/') { mode='line'; i++; continue; }
    if (c === '/' && next === '*') { mode='block'; start=line; i++; continue; }
    if (c === '*' && next === '/') return '多余注释结束符 @'+line;
    if (c === '"' || c === "'" || c === '\x60') { mode=c; start=line; continue; }
    if (c === '/' && (!previous || '([{,;:=!&|?+-*%^~<>'.includes(previous) || previous==='return')) {
      mode='regex'; regexClass=false; start=line; continue;
    }
    if ('([{'.includes(c)) stack.push({token:c,line});
    if (Object.hasOwn(closing,c)) {
      const open=stack.pop();
      if (c === '}' && open?.token === 'interpolation') { mode='\x60'; start=open.line; continue; }
      if (closing[c] !== open?.token) return '括号不匹配 @'+line;
    }
    if (/[a-zA-Z_$]/.test(c)) {
      const begin=i;
      while (i+1<source.length && /[\w$]/.test(source[i+1])) i++;
      previous=source.slice(begin,i+1);
    } else previous=c;
  }
  if (!['code','line'].includes(mode)) return '文件结尾未闭合 '+mode+' @'+start;
  if (stack.length) return '括号未闭合 @'+stack.at(-1).line;
  return '';
}

const files=process.argv.length>2 ? process.argv.slice(2) : walk(path.join(root, 'entry/src')).filter(file => file.endsWith('.ets'));
let failures=0;
for (const file of files) {
  const error=check(fs.readFileSync(file,'utf8'));
  if (error) { failures++; console.error(path.relative(root,file),error); }
}
console.log('检查 '+files.length+' 个 ArkTS 文件，异常 '+failures+' 个');
process.exitCode=failures || !files.length ? 1 : 0;
